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
| `rw_*`, `PF_LOCK`, `NET_LOCK` | `mrlock` ; NET_LOCK = verrou propre à PF (ioctl en écriture, paquets en lecture) ; confirmé par la v4 (accroches à spl0, on peut dormir) |
| `timeout_*`, `task_*` | un fil noyau du module (`pftask`, `sthread_create`) exécute temporisations et tâches ; le gestionnaire `itimeout` ne fait que mettre en file et réveiller (`sv_signal`) |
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
| `in_pcblookup*`, `inp_pf_sk` (règles `user`/`group`, lien socket) | `in_pcblookupx` d'IRIX sur `tcb`/`udb` ; lien socket ↔ état tenu à part par la couche |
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

1. ~~Contexte d'appel des accroches~~ — **levée (v4, 1/1/2027)** : toujours spl0, pile
   noyau, depuis xthreads netproc, uthreads ou sthreads (proto/NOTES.md). PF_LOCK et
   `rwlock` → `mrlock` ; `mutex` d'OpenBSD → verrous tournants.
2. ~~Signature de `read_random`~~ — **levée** : `u_int read_random(void *buf, u_int count)`
   (Yarrow de rand.a, à la FreeBSD).
3. La carte IOC3 recalcule-t-elle la somme à partir des adresses réécrites (NAT) ?
4. Ordre de chargement/déchargement sûr avec des états en mémoire (zones kmem à libérer).

## Étape 3a : état (1/1/2027)

Les 9 fichiers de PF (`pf`, `pf_if`, `pf_ioctl`, `pf_lb`, `pf_norm`, `pf_osfp`,
`pf_ruleset`, `pf_syncookies`, `pf_table`) **compilent avec MIPSpro** (c99, options
noyau IP30, pf.c en -O1), sans déclaration implicite ni conflit de macro ; restent des
avertissements de conversion 64 → 32 bits, comme sur OpenBSD LP64. Rien n'est encore lié :
les fonctions `pf_irix_*`, `pf_m_*`, `pf_mtx_*`, `pf_rw_*`, `pf_pool_*`, `pf_timeout_*`…
sont déclarées, à écrire en 3c.

    sh irix/build.sh [fichier ...]   # journaux dans build/log, objets dans build/obj

Organisation :

- `upstream/` reste intact. `irix/transform.pl` en fait des copies dans `build/src` :
  membres absents des structures IRIX réécrits en macros (`m->m_pkthdr` →
  `PF_PKTHDR(m)`, `ifp->if_xname`, `if_pf_kif`, `if_groups`, `inp_pf_sk`, `rt_ifidx`,
  `rt_labelid`, `so_euid/egid/cpid`), `m_data` → `m_off`/`mtod`, macros variadiques GNU →
  C99, boucle sur les adresses d'une interface, identité de l'appelant de l'ioctl.
- `irix/include/` : `pf_compat.h` (noyau OpenBSD : cdefs, KASSERT, bool = `_Bool`, temps,
  aléa, atomiques, en-tête de paquet), `pf_irix_net.h` (pile réseau : constantes TCP/ICMP
  manquantes, sockaddr, routes, PCB, sorties, sommes de contrôle), ombres de `sys/` (mutex,
  rwlock, timeout, pool, percpu, pclock, refcnt, malloc…) et de `net/`, `netinet/`.
- `irix/guards.txt` + `mkguards.sh` : ombres gardées des en-têtes IRIX **sans garde
  d'inclusion** (`ip_icmp.h`, `udp.h`, `tcp_var.h`, `if_types.h`, `sys/stream.h`…).

Décisions prises en chemin :

- **sockaddr sans octet de longueur** sur IRIX (disposition 4.3BSD, famille sur 16 bits) :
  les clefs radix des tables de PF utilisent les dispositions `sockaddr_in_new` /
  `sockaddr_in6_new` qu'IRIX déclare pour ses sockets de routage ; les adresses passées à
  IRIX (`rtalloc`) restent au format IRIX (les `->sin_len =` sont supprimés).
- `malloc`/`free` : `sys/stream.h` d'IRIX les définit (kern_malloc) ; l'ombre
  `sys/malloc.h` l'inclut d'abord puis les remplace par `pf_malloc`/`pf_free`.
- `log()` : celle du noyau IRIX (prototype identique à `netinet/ip6_var.h`).
- `ip_send`/`ip6_send` (RST, syncookies) sont appelés verrous de PF tenus : mise en
  file pour le fil `pftask`, sinon `ip_output` → `if_output` → `pf_test` se bloquerait.
- Étiquettes de route (`rtlabel`) : refusées (EBUSY au chargement de la règle) ;
  domaines de routage : 0 ; multipath : non ; files `queue` : `ifq_attach` sans effet.
- Règles `user`/`group` : `in_pcblookupx` d'IRIX sur `tcb`/`udb` (une table par
  protocole, v4 et v6) ; uid/gid/pid lus dans la socket par la couche.
- `IN6_IS_SCOPE_EMBED` gardée telle qu'OpenBSD : **à vérifier** si IRIX range l'index
  d'interface dans les octets 2-3 des adresses lien-local (KAME) en interne.
- Sources d'OpenBSD à ajouter pour l'édition de liens : `netinet/in4_cksum.c`,
  `netinet6/in6_cksum.c`, `netinet/inet_nat64.c`, `net/radix.c` (renommé), `crypto/`
  (md5, sha2, siphash), `lib/libkern` (strl*, strnlen).

## Étape 3b : cribles MIPSpro (1/1/2027)

Cribles de `~/brimbelle/tools/mipspro` passés sur les copies transformées (`build/src`) et
sur `irix/include` : tous propres sauf `findstalemember` (bogue 7) sur pf.c l. 8491 et
8523 (`pd.dir`, pf_test) → pf.c compilé en -O1 (build.sh). Bogue 1 : aucun tableau
d'agrégats à désignateurs (seuls trois initialiseurs `{ .champ = ... }` de structure
automatique unique dans pf_ioctl.c, non concernés). Bogue 2 (`!(bool)`) : rien.
À refaire sur les fichiers `pf_irix_*.c` de 3c.

## Étape 3c : le module (1/1/2027)

`sh irix/build.sh` compile 25 fichiers (PF, radix renommé `pf_rn_*`, md5/sha2/siphash,
strl*/strnlen, in4/in6_cksum, inet_nat64, subr_tree, couche `pf_irix*.c`) ;
`ld -64 -r -o build/pf.o build/obj/*.o` : 86 symboles importés, tous dans `re/unix.syms`,
aucun symbole du module en double avec le noyau. Cribles MIPSpro propres sur les fichiers
nouveaux.

- Module : préfixe `pfdev` (`ml ld -v -c build/pf.o -p pfdev`), `/hw/pf` en 0600, PF
  chargé **désactivé** (`pfctl -e`). Déchargement en deux `ml unld`, PF arrêté (`pfctl -d`) ;
  la mémoire des règles et états restants n'est pas rendue (signalé).
- ioctl : codage d'OpenBSD (`pf_ioccom.h`, taille sur 13 bits ; IRIX n'en garde que 8,
  les DIOC* auraient été tronqués), commande élargie `(u_long)(u_int)cmd`, appelants 64 bits
  seulement (`EINVAL` sinon). Un seul mineur : IRIX n'appelle close qu'au dernier close.
- Accroches : `ipf_process` en entrée seulement (toute sortie passe par `if_output`),
  table netproc IPv6 (l'`ifheader` retiré puis remis autour de `pf_test`), `if_output`
  (famille lue dans le paquet). NET_LOCK partagé autour de `pf_test`, relâché avant de
  passer le paquet plus loin. `ip_sum` recalculé en sortie après `pf_test` (IRIX le calcule
  avant `if_output`). Mbufs « extended » : refusés quand PF tourne (compteur).
- Émissions de PF (RST, syncookies, erreurs ICMP, route-to) : file vidée par `pftask`,
  paquets marqués `PF_IRIX_M_GENERATED` (0x80 de `m_flags`) ou envoyés par `pftask`
  (`pf_irix_sender`, erreurs ICMP que construit IRIX) : non refiltrés.
- Pas encore : émission IPv6 (7e argument d'`ip6_output`), af-to, fragmentation pour
  route-to, `delay`, files (`queue`), règles user/group, `IN6_IS_SCOPE_EMBED` à vérifier,
  paquets retenus par ARP refiltrés à leur départ.
- `tcp_iss` : `netinet/tcp_seq.h` d'IRIX le *définit* ; ombre qui le renomme et déclare
  le vrai en `extern` (pf_tcp_iss le lit).

## Étape 3d : pfctl (1/1/2027)

`sh irix/pfctl/build.sh` (après `sh irix/build.sh`) : pfctl d'OpenBSD 8.0 en `-64`, MIPSpro
c99 -O2, 27 fichiers, libc et libgen d'IRIX seulement → `build/pfctl/pfctl`. parse.y par
bison -y (à la construction seulement). Cribles MIPSpro propres.

- En-têtes utilisateur : `irix/pfctl/include` (pfvar.h y trouve son propre `pf_irix_net.h`),
  ombres gardées de `netinet/*.h`, `sys/types.h` qui ajoute les types et macros d'OpenBSD
  (MIPSpro ignore `-include`) ; constantes communes au module dans `irix/include/pf_netconst.h` ;
  codage des ioctl commun (`pf_ioccom.h`).
- **Accord des structures** : `sh irix/pfctl/layout.sh` compile `layout.c` (engendré depuis
  pfvar.h : sizeof de chaque structure partagée et des arguments d'ioctl, offsetof de leurs
  membres) avec les options du module et avec celles de pfctl, et compare par `nm` :
  **603 contrôles, accord complet** (pfioc_rule 3432 octets, time_t 4, sa_family_t 2).
- `compat.c` : asprintf (vsnprintf d'IRIX tronqué = octets écrits), arc4random sur
  /dev/urandom, fgetln, freezero, uid_from_user/gid_from_group, sysctl (clusters, mémoire par
  sysmp, rtable 0 seule), CLOCK_BOOTTIME par times() (= lbolt, 32 bits non signés),
  **getifaddrs** : interfaces par if_nameindex, adresses par les énumérations d'alias
  `SIOCLIFADDR`/`SIOCLIFADDR6` (famille à remplir dans ifra_addr ; la réponse au cookie -1
  est vide) — SIOCGIFCONF/SIOCGIFCONF6 ne donnent qu'une adresse par interface ;
  `sdl_index` rempli (à 0, pfctl attachait ef0 aux règles sans interface).
- Transformation (`irix/pfctl/transform.pl`) : sin_len/ss_len, prototypes en `u_int8_t` pour
  une famille (sa_family_t d'IRIX = 16 bits), macros variadiques GNU, `/dev/pf` → `/hw/pf`,
  `/etc/pf.os` → `/usr/brimbelle/etc/pf.os` (importé dans upstream/openbsd-8.0/etc).
- Pas encore : groupes d'interfaces côté pfctl (`SIOCGIFGMEMB` → ENOTTY : `egress`, `all`
  non reconnus par le parseur), tables de routage autres que 0, files.

## Étape 3e : essais (1/1/2027)

- 19:50 : **panique** à la première activation (`pfctl -f tests/pass-all.conf -e`) :
  « non-M_PKTHDR is passed to pf_test ». M_PKTHDR vaut 0 sur IRIX, le contrôle de pf_test
  échouait sur tout paquet. Neutralisé par transform.pl, build.sh refuse tout autre test de
  M_PKTHDR (3c761cc). Vidage : /var/adm/crash/vmcore.1.
- 20:00 : module rechargé, **PF actif avec `pass all`** : au bout de 38 s, 329 recherches,
  244 correspondances, 9 états (UDP sur lo0, TCP sortant IPv4 jusqu'à TIME_WAIT, ICMPv6
  entrant du routeur), aucun compteur d'erreur. Depuis octane : ping, HTTPS IPv4 et IPv6,
  DNS (host, dig), ssh : tout passe. (`nslookup` d'IRIX échoue sans rapport avec PF : le
  routeur n'a pas de nom inverse.)
- 20:15 : `tests/block-test.conf` chargé (PF actif), vérifié depuis 198.51.100.100 (curl) :
  port 111 (portmapper à l'écoute) **refusé en 6-7 ms** à chaque essai : RST émis par PF
  via la file de pftask ; port 6000 : **SYN jeté**, expiration (4 s) ; port 22 : inchangé.
  Journal propre.
- Émission IPv6 écrite (pf-new.o, pas encore chargé) : ip6_send (RST) et icmp6_error passent
  par la file de pftask vers les fonctions d'IRIX. Le 7e argument d'ip6_output d'IRIX est
  la position de la somme dans l'en-tête de transport, à calculer par ip6_output (TCP 16,
  UDP 6, ICMPv6 2 chez ses propres appelants, lus dans ipv6.a) ; -1 : aucune, les paquets de
  PF ont la leur. icmp6_reflect vérifie un ifp nul ; on lui passe l'interface d'entrée.
- Pas de réassemblage en sortie (transform.pl, les deux portes de pf_norm.c) : sur IRIX,
  l'accroche if_output voit les fragments déjà découpés par ip_output/ip6_output ; un paquet
  réassemblé arriverait au pilote plus grand que le MTU. Le module chargé le 1/1 à 20:00 ne
  l'a pas encore (risque limité : NFS en TCP, 0 fragment émis).
- 20:20, premier relevé (19 min 33 s actif) : 145 états créés, 140 supprimés, 5 en cours
  (purge OK, horloge de PF juste) ; aucun compteur d'erreur sauf **short 12** (≈ 1 / 100 s).
  Pas les ICMP d'erreur d'IRIX (port injoignable reçu 3 fois sur 3 depuis le réseau).
  Diagnostic ajouté : REASON_SET note raison, fichier et ligne (transform.pl) ; avec
  `pfctl -x notice`, pfdev_filter journalise tout rejet qui n'est pas dû à une règle
  (ligne de PF, interface, sens, longueur, 48 premiers octets), 64 fois au plus par chargement.
- 20:27, pf-new.o chargé avec tables-norm-v6.conf et `-x notice` : port 111 ouvert (pas dans
  <probe>), 6000 jeté, ssh OK (scrub max-mss). **RST IPv6 OK** (curl -6 http: refus immédiat,
  https: 200). **Réassemblage OK** : 4000 octets UDP en 3 fragments, IRIX voit 0 fragment
  et répond « port injoignable » au datagramme entier. **ICMPv6 de PF : inexploitable** :
  send() renvoie EACCES (accroche, comme OpenBSD), l'ICMPv6 est émis mais PF le juge
  « ICMP error message too short (ip6) » à son retour (c'est aussi un « short »), passé par
  pass all ; le socket ne reçoit rien. Le diagnostic ne voyait que les rejets : il retient
  désormais la 1re raison hors « match », passé ou non, 96 octets (build/pf-diag.o).
- 20:37, **table OK** : -T add 198.51.100.100 → port 111 refusé 2 s plus tard, -T delete →
  rouvert 1 s plus tard (sonde toutes les 2 s depuis le réseau).
- 20:39, pf-diag.o : les « too short » ne se reproduisent pas (ni curl -6, ni dig, ni
  python) ; origine des 3 de 20:27 inconnue. ICMPv6 : même IRIX seul ne fait pas parvenir
  son « port injoignable » IPv6 à un socket UDP connecté (::1 et adresse globale), alors
  que l'IPv4 marche (127.0.0.1). **Confirmé PF inactif** (20:41:58-20:42:28, tests/icmp6-self.py :
  rien reçu non plus) : limite de la pile IPv6 d'IRIX, pas de PF. `return-icmp6` est émis
  mais sans effet visible pour les applications UDP d'octane ; préférer `block return` (RST)
  en TCP, ou `block drop`, en IPv6.
  « pf: pf: stopped » : tel quel dans OpenBSD (PF_DEBUGNAME + message), gardé.
- 20:50, préparation NAT/route-to : **deux défauts de routage corrigés avant tout essai**.
  rtisvalid(NULL) déréférençait (panique sur route-to sans route) ; rtalloc1() d'IRIX veut
  route_lock tenu en accès (il le promeut pour cloner) et rtfree() tenu en écriture (deux
  panic() dans route.o) : pf_irix_rtalloc prend ROUTE_RDLOCK, rtfree devient
  rtfree_needlock. ip_output relâche route_lock avant if_output, ip_input ne le prend pas
  (bsd.a désassemblé) ; pf_test relâche PF_LOCK avant pf_route. Objet build/pf-nat.o.
  Essais : tests/nat-route.conf, tests/nat-route-check.sh (côté octane). L'espace de travail
  est derrière un NAT (203.0.113.2) : octane ne peut pas le joindre, pas de témoin externe.
- 20:53, **panique n°2** au `pfctl -f tests/nat-route.conf` (le journal de doas n'a pas eu le
  temps de l'écrire ; analysis.2 dans /var/adm/crash) : pfioctl → pf_addr_setup →
  pfi_dynaddr_setup → pfi_kif_update → pfi_dynaddr_update → pfr_dynaddr_update →
  pf_rn_walktree → **pfr_walktree**, « Read Address Error » à ke + 0x64. `struct in6_addr`
  d'IRIX contient `__uint64_t u6_addr64[2]` : `struct pf_addr` est alignée sur 8 (4 sous
  OpenBSD) et MIPSpro la copie par ld/sd ; `*SUNION2PF(&ke->pfrke_sa, AF_INET)` pointe sur
  sin_addr, décalage 4. 1re résolution d'adresse dynamique `(ef0)` dans le noyau. Corrigé :
  les 4 copies passent par bcopy (transform.pl), build.sh refuse `= *SUNION2PF` ; aucune
  autre copie de pf_addr depuis un pointeur non aligné (PF_ACPY copie par mots de 32 bits),
  seule IN6_PREFIX64 lit s6_addr64 (inutilisée). Vérifié au désassemblage. build/pf-dyn.o.
- 22:48, pf-dyn.o + tests/nat-route.conf (`(ef0)`) : **aucune panique, tout passe**. NAT TCP
  (https 200), UDP (dig via le routeur), ICMP (ping 3/3) ; rdr-to 2222 → ssh (bannière) et
  **2223 → 127.0.0.1:22 aussi** (IRIX accepte le bouclage arrivé par ef0) ; route-to par le
  routeur : http 200 ; route-to vers .250 : échec et `198.51.100.250 (incomplete)` dans
  arp -a ; reply-to vers .251 : connexion au portmapper expirée, `.251 (incomplete)`.
  `pfctl -s states` : 443 26732 → **61044**, DNS 26746 → **61115** (plages respectées,
  réponse UDP revenue) ; route-to affichés `{198.51.100.1}` et `{198.51.100.250}`.
  **Étape 3e : fonctions essayées, reste l'essai de durée.**
- 23:00, `etc/pf.conf.octane` (ping et ssh du réseau local en v4/v6, ND/RA/MLD, DHCP du routeur,
  tout en sortie). `proto icmp6` était refusé : /etc/protocols d'IRIX nomme 58
  « ipv6-icmp », alias « ICMP6 » (casse) ; pfctl se rabat sur les noms d'OpenBSD
  (pf_irix_getprotobyname, compat.c). layout.sh : 603, d'accord.
- Prêts : tests/tables-norm-v6.conf (table <probe>, scrub max-mss, réassemblage, RST et
  ICMPv6 sortants) et tests/frag-send.pl (datagrammes UDP de 4000 octets).
- Reste à essayer : durée (purge des états, expiration), tables, IPv6 bloqué (block return
  en IPv6 ne renvoie rien : émission IPv6 pas encore écrite), normalisation et fragments,
  route-to.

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

## Étape 3f : brim_pf, et la panique du démarrage (1/1/2027)

- brim_pf 8.0-1 installé et activé (règles de `etc/pf.conf.octane`) : panique à chaque démarrage
  (analysis.3 : `pftask` → `icmp_error` d IRIX → `in_broadcast`, TLB miss). Le 4e argument de
  `icmp_error` d IRIX est l interface de réception, lue pour toute destination unicast ; le
  module passait NULL. Jamais vu avant : `block return` n avait été essayé qu en TCP (RST) et
  en IPv6 ; le premier « port unreachable » UDP IPv4 (un paquet du réseau local au démarrage)
  suffisait. Corrigé en deux temps : 0fb60e0 (interface du paquet, sinon abandon compté) puis
  2aa9b70 (la copie de `pf_send_icmp`, faite par `m_copym`, hérite de `ph_ifidx`).
- Vérifié avec `build/pf-icmp2.o` : 200/200 refus UDP depuis le réseau local, refus TCP en
  6–8 ms, ssh, HTTPS v4/v6, NFS sur TCP (4 partages, 41 Mo lus), aucun message.
- Activer des règles à état coupe les connexions TCP ouvertes avant `pfctl -e` (pas d état :
  RST par `block return`), comme sous OpenBSD ; NFS se reconnecte.
- 8.0-2 au démarrage : PF activé par S31brim_pf APRÈS les montages NFS lancés par S30network ;
  leurs connexions TCP, sans état, restaient muettes (les réponses de nfs-server, RST compris,
  bloquées à l entrée : le client retransmet jusqu à l expiration TCP). 8.0-3 : S29brim_pf
  (avant le réseau, comme OpenBSD avant netstart) et K41brim_pf (après l arrêt du réseau).
  De même, `restart` (déchargement) perd les états : préférer `reload`.
