# PF d'OpenBSD 8.0 sur IRIX 6.5.30 (IP30) — plan du portage

Sources intactes : `upstream/openbsd-8.0/` (commit d'import dfa48e2). Prototype et contrat
des accroches : `proto/NOTES.md`. Principe : **ne modifier le code d'OpenBSD que là où c'est
inévitable** ; tout le reste passe par des en-têtes de compatibilité (`irix/include/`) et une
couche `irix/pf_irix.c`, pour pouvoir reprendre les versions suivantes d'OpenBSD.

Taille : noyau ≈ 23 700 lignes après retrait des options absentes (pf.c 9 200,
pf_ioctl 4 600, pf_table 2 900, pf_norm 1 700, pf_lb, pf_if, pf_osfp, pf_ruleset,
pf_syncookies, pfvar.h 2 000, pfvar_priv.h 700) ; pfctl ≈ 11 000 lignes + parse.y.

## Points d'interception (établis à l'étape 2)

| Sens | Point | PF |
|---|---|---|
| entrée IPv4 | `ipf_process(m, if_index, IPF_IN)` | `pf_test(AF_INET, PF_IN, …)` ; NULL = rejeté (m_freem fait) |
| entrée IPv6 | table netproc, `network_input_setup(AF_INET6, f)` → `ip6_input(m, arg)` | `pf_test(AF_INET6, PF_IN, …)` sur le paquet après `ifh_hdrlen` |
| sortie v4+v6 | enveloppe de `ifp->if_output` (offset 104) | `pf_test(af, PF_OUT, …)` ; rejet = m_freem + EACCES |
| sortie (ipf_process OUT) | ignorée | ne voit que l'ICMP, déjà vu par if_output |

Les interfaces ajoutées plus tard seront enveloppées par scrutation (itimeout) et à chaque ioctl.

## Fonctions d'OpenBSD absentes et leur équivalent

| OpenBSD | IRIX / décision |
|---|---|
| `NPFLOG`, `NPFSYNC`, `NPFLOW`, `NCARP`, `NBPFILTER`, `NKSTAT` | 0 (blocs `#if` retirés d'office) ; pflog remplacé plus tard par un périphérique maison |
| `pool_init/get/put`, `pool_sethardlimit` | `kmem_zone_init/alloc/zalloc/free` (KM_NOSLEEP dans le chemin des paquets) ; limites comptées dans l'enveloppe |
| `malloc/mallocarray/free(p, type, size)` | `kmem_alloc/kmem_zalloc/kmem_free(p, size)` |
| `mtx_*`, `pc_*` (pclock), `smr_*` | verrous tournants IRIX (`mutex_spinlock`) ; smr = rien sous verrou |
| `rw_*`, `PF_LOCK`, `NET_LOCK` | `mrlock` ; NET_LOCK = verrou propre à PF (ioctl en écriture, paquets en lecture) — **à revoir selon le contexte d'appel des accroches** (voir inconnues) |
| `timeout_*`, `task_*` | `itimeout/untimeout` ; task = itimeout à délai nul |
| `refcnt_*`, `atomic_*`, `counters_*`, `cpumem_*` | `atomicAddInt/Long`, `__compare_and_swap` ; compteurs simples (1 CPU sur octane, atomiques quand même) |
| `getuptime`, `gettime`, `getnsecuptime`, `nanouptime`… | `lbolt/HZ`, `time`, `nanotime`, `microtime` |
| `arc4random*` | générateur Yarrow du noyau IRIX (`read_random`, signature à confirmer) |
| `SipHash24`, `SHA512`, `MD5` | fichiers `sys/crypto` d'OpenBSD embarqués |
| `rn_*` (radix des tables) | `sys/net/radix.c` d'OpenBSD embarqué, **renommé `pf_rn_*`** (les `rn_*` du noyau IRIX ont d'autres signatures) |
| `strlcpy`, `strlcat`, `strnlen` | `sys/lib/libkern` d'OpenBSD embarqué |
| `m_copyback`, `m_copydata`, `m_getptr`, `m_split`, `m_copym`, `m_dup_pkt`, `m_tag_*`, `m_calchdrlen`… | écrites dans la couche (IRIX a `m_pullup`, `m_cat`, `m_adj`, `m_length`, `m_copy`) |
| `m_pkthdr.len` | `m_length()` |
| `m_pkthdr.pf.*` (flags, tag, statekey, prio, qid, delay, routed, inp) | pas d'en-tête de paquet sur IRIX : structure `pf_mtag` tenue à part pendant l'appel de l'accroche ; lien statekey et inp abandonnés (PF retombe sur la recherche) ; `tag`/`tagged` valables à l'intérieur d'un même passage |
| `m_pkthdr.csum_flags` (`M_TCP_CSUM_OUT`…) | `M_CKSUMMED` : en sortie = la carte calcule tout (champ 0xffff), ne pas corriger ; en entrée = déjà vérifié |
| `ph_rtableid`, `rdomain`, `rtable_*` | 0 partout (pas de domaines de routage sur IRIX) |
| `ifp->if_xname`, `if_pf_kif`, `if_groups`, `if_addrhook_*` | nom construit (`if_name`+`if_unit`), table par `if_index`, groupes synthétisés (`all`, `lo`, `egress`), scrutation des adresses |
| `if_get/if_put` | `ifindex2ifnet[]` |
| `in_pcblookup*`, `inp_pf_sk` (règles `user`/`group`, lien socket) | plus tard ; règles `user`/`group` refusées au début |
| `route-to`, `reply-to`, `dup-to`, `af-to`, `divert-to`, files `queue` | refusés au début (pfctl charge les règles, l'ioctl répond EOPNOTSUPP) ; route-to ensuite par `if_output` d'origine |
| `sysctl_*`, `kstat_*` | retirés |
| `copyin/copyout` | identiques |
| ioctl `/dev/pf` | pilote caractère hwgraph `/hw/pf` (+ lien `/dev/pf` à créer par root) ; IRIX ne code que 8 bits de taille (`IOCPARM_MASK 0xff`) et ne copie rien : copie par commande avec la vraie taille |

## pfctl

- **Compilé en -64** : les structures d'ioctl de PF contiennent des pointeurs et des `long`,
  et le noyau d'IP30 est en 64 bits ; un pfctl n32 ne s'accorderait pas avec lui.
  Dépendances : libc et libm 64 bits d'IRIX (`/usr/lib64`), rien de brimbelle.
- Manquent dans la libc d'IRIX : `err/warn…`, `strtonum`, `reallocarray`, `strndup`,
  `strsep`, `inet_net_pton`, `MD5*` (sources OpenBSD importées), `asprintf/vasprintf`
  (à réécrire sur vsnprintf, attention à `snprintf(NULL,0) = -1`), `arc4random` (lire
  `/dev/urandom`, présent), `getifaddrs` (à écrire avec `SIOCGIFCONF`).
  `strlcpy/strlcat`, `getaddrinfo`, `if_nametoindex` existent. `sysctl` existe mais avec
  d'autres MIB : ses 3 usages sont à remplacer.

## Compilateur

MIPSpro c99, options de `Makefile.kernloadio` pour IP30 (cf. `proto/build.sh`). Passer
d'abord les cribles de `~/brimbelle/tools/mipspro` (initialisations désignées de tableaux
d'agrégats, `!(bool)`, membres anonymes, tableaux [0], membres périmés à -O2…) sur le code
importé, puis `MAKEFLAGS=-k` pour voir tous les refus en une passe. Le sprintf du noyau
ne connaît ni précision ni largeur, et lit mal les `int` au-delà du 8e argument : passer
des `long`. `lbolt` est un `time_t` de 32 bits.

## Inconnues à lever en cours de route

1. **Contexte d'appel des accroches** : fil noyau (netproc, fil d'interruption) où l'on
   peut dormir, ou contexte où seuls les verrous tournants sont permis ? Détermine le choix
   mrlock / mutex_spinlock pour PF_LOCK. À mesurer (prototype v4) avant d'écrire les verrous.
2. Signature de `read_random` (désassemblage).
3. La carte IOC3 recalcule-t-elle la somme à partir des adresses réécrites (NAT) ?
4. Ordre de chargement/déchargement sûr avec des états en mémoire (zones kmem à libérer).

## Étapes

- **3a** en-têtes de compatibilité + bouchons : faire compiler (sans lier) chaque fichier
  de PF avec MIPSpro.
- **3b** cribles MIPSpro et corrections.
- **3c** `pf_irix.c` : init/déchargement, accroches → `pf_test`, `/hw/pf` et ioctl.
  Premier chargement en `pass all` puis `block` sur un port de test.
- **3d** pfctl -64 et sa compatibilité libc.
- **3e** essais : `pfctl -si/-sr/-ss`, règles, états (TCP, UDP, ICMP, IPv6), tables,
  normalisation et fragments, puis NAT/rdr, journal, route-to.
- **3f** paquet brimbelle (`brim_pf`), pages de manuel, script d'init.
