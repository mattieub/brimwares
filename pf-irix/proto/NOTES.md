# PF sur IRIX — étape 2 : prototype `pfproto`

## Contrat de l'accroche (désassemblage de /var/sysgen/boot/bsd.a, IRIX 6.5.30)

`struct mbuf *(*ipf_process)(struct mbuf *m, int if_index, int dir)` (netinet/ipfilter.h)

- `ipinit()` la remet à NULL au démarrage : un module la place après coup.
- Entrée (`ip_input.o`) : appelée après le contrôle de version et de somme de l'en-tête IP,
  après `ipfilter_kernel()` (ipfilterd) si `ipfilterflag`, avant les contrôles de `ip_len`
  et le réassemblage. Arguments : `(m, ifp->if_index, IPF_IN)` ; `if_index` lu à l'offset 24
  de `struct ifnet`. Retour NULL → compteur incrémenté et retour, **sans m_freem** : c'est au
  filtre de libérer. Retour non NULL → l'en-tête est relu depuis le mbuf renvoyé (`m_pullup`
  si besoin) : le filtre peut remplacer la chaîne.
- Sortie (`ip_output.o`), deux appels : paquet entier, après le calcul de `ip_sum`, juste
  avant `if_output` ; et **un appel par fragment** dans la boucle de fragmentation.
  Arguments : `(m, ifp->if_index, IPF_OUT)`. Après l'appel, `ip_dst` est comparé à sa valeur
  d'avant (réécriture de destination prévue → autre chemin).
- **IPv6 n'est pas accroché** : ni `ip6_input.o` ni `ip6_output.o` (ipv6.a) ne référencent
  `ipf_process`. Seuls ip_input.o et ip_output.o de bsd.a le font. ef0 a une adresse IPv6
  globale : un PF branché ici laisserait IPv6 sans filtre.
- Symboles utiles exportés : `ifindex2ifnet` (struct ifnet **), `if_index` (int),
  `ifhead_lock`, `m_freem`, `m_pullup`, `hwgraph_*`, `lbolt` (time_t 32 bits).
- mbuf IRIX : `mtod` = `m + m_off`, drapeau `M_CKSUMMED` (« link-level handles checksums »).

## Résultats de la v1 (chargée le 1/1/2027, id 6)

- index 1 = ef0, index 2 = lo0 ; **lo0 passe par l'accroche** (entrée et sortie ICMP), y compris
  les paquets vers notre propre adresse ef0.
- **Aucun TCP ni UDP sortant** n'atteint l'accroche, même depuis une socket AF_INET (inet4.pl) :
  `tcp_output` fait `if (!(inp_flags & INP_COMPATV4)) return tcp6_output(tp)` (inp_flags à
  l'offset 108), et `ip6_output` fabrique lui-même l'en-tête IPv4 des paquets IPv4 puis appelle
  `if_output` (il importe in_cksum, looutput, ifindex2ifnet). En sortie, l'accroche ne voit que
  l'ICMP (et sans doute raw / routé), fragments compris (un appel par fragment).
- Entrée : sommes TCP/UDP justes sur ef0 ; sur lo0 elles ne sont pas calculées (M_CKSUMMED,
  84 « mauvaises » = les 84 paquets de lo0). Remplissage Ethernet : ip_len < longueur de chaîne.
- Le sprintf du noyau ignore `%.8s` (et sans doute les largeurs).

## Points d'interception retenus (v2)

- Entrée IPv4 : `ipf_process` (voit tout, lo0 compris, après contrôle de l'en-tête).
- Entrée IPv6 : table `netproc` par famille. `network_input_setup(af, f)` (netisr.o, exporté)
  écrit `table[af] = f` (29 entrées, table statique). `netproc` appelle
  `table[ifh_af](m, &netproc_data[...])`, m commençant par `struct ifheader`
  {ifp, hdrlen, af (offset 10)} ; le paquet IP est à `ifh_hdrlen`. Enregistrés : ip_input
  (AF_INET, statique, non exporté), ip6_input (AF_INET6 = 24, exporté), if_ether, if_is,
  raw_usrreq. On remplace AF_INET6 par une enveloppe qui rappelle `ip6_input`, et on le
  remet au déchargement.
- Sortie IPv4 et IPv6 : enveloppe de `ifp->if_output` (offset 104) par interface ; `looutput`
  n'est jamais comparé par adresse dans bsd.a/ipv6.a (seulement `jal looutput` direct pour le
  bouclage multicast de ip6_output/ip_mloopback, qui échappe donc à l'enveloppe).

## Résultats de la v2 (chargée le 1/1/2027 ; déchargement en deux temps de la v1 : OK)

- if_output voit tout : IPv4 TCP/UDP/ICMP sur ef0 et lo0, IPv6 sur ef0 et lo0 ; le réseau
  (ssh compris) a fonctionné normalement. nonip_out=0, maxactive=1, badif=0.
- L'entrée IPv6 par la table netproc fonctionne (ef0 et lo0). Premier mbuf : l'en-tête
  TCP n'y est pas toujours (split) → PF devra faire des m_pullup.
- ipf_process en sortie ne voit que l'ICMP, qu'if_output voit aussi : PF filtrera la
  sortie à if_output seulement.
- Sommes en sortie : IPv6 calculées par logiciel, justes. IPv4 TCP/UDP : M_CKSUMMED sur
  presque tous les paquets, et AUCUNE somme juste (ni pseudo-en-tête seul) ; ef0
  (flags 0x8415c43) et lo0 (0x8001849) ont IFF_CKSUM (0x1000) → la carte (IOC3) finit le
  calcul, lo0 ne le fait pas. En-tête IPv4 toujours juste. À comprendre avant le NAT (v3 :
  échantillons champ / somme des données / pseudo-en-tête).

## Résultats des tests de rejet et de la v3 (1/1/2027)

- Rejet en entrée par ipf_process (m_freem + NULL) : le ping d'une autre machine reste sans
  réponse, aucun incident.
- Déchargement de la v2 (if_output et table AF_INET6 restaurés) : OK, ping normal ensuite.
- Rejet en sortie dans l'enveloppe if_output (m_freem + EACCES) : ping affiche
  « sendto: Permission denied ». PF pourra renvoyer EACCES comme ip_output d'OpenBSD.
- Sommes IPv4 TCP en sortie sur ef0 avec M_CKSUMMED : le champ vaut toujours 0xffff
  (zéro en complément à un) ; ni somme partielle ni pseudo-en-tête : le pilote/IOC3 calcule
  toute la somme à l'émission. lo0 ne la calcule jamais et son entrée ne la vérifie pas.
  → PF : en sortie, si M_CKSUMMED, ne pas corriger la somme (équivalent de
  M_TCP_CSUM_OUT) ; à vérifier au NAT que l'IOC3 prend bien les adresses réécrites.
  En entrée sur ef0, M_CKSUMMED = somme déjà vérifiée par la carte, et juste.
- sprintf du noyau : les int passés après le 8e argument (sur la pile) sortent avec des bits
  de poids fort parasites ; seuls les 32 bits bas sont justes → tout passer en long/%ld.

## Résultats de la v4 : contexte d'appel (chargée le 1/1/2027 à 17 h 53, id 6)

Chaque appel est classé par type de fil (`curthreadp->k_type`), par spl (`isspl0`) et
par pile (`private.p_kstackflag`). Relevé final à 18 h 21, après ~28 min de trafic
(Mattieu + observe.sh) :

| point | xthread | sthread | uthread | spl relevé | pile |
|---|---|---|---|---|---|
| ipf_process (IPv4 entrée) | 3691 | 2 | 15 | 0 | noyau 3708 |
| table netproc (IPv6 entrée) | 148 | 0 | 0 | 0 | noyau 148 |
| if_output (sortie v4+v6) | 1794 | 6 | 2774 | 0 | noyau 4574 |

Aucun appel à spl relevé, aucun sur la pile d'interruption : l'entrée vient des fils
netproc (xthreads), la sortie du fil du processus émetteur (uthread) ou de netproc
(réponses, TCP). → Les accroches peuvent prendre des verrous dormants : PF_LOCK et les
`rwlock` d'OpenBSD sur `mrlock`, les `mutex` d'OpenBSD sur verrous tournants.

## Questions auxquelles le prototype répond (une fois chargé)

lo0 vu ou non, fragments en entrée/sortie, chaîne de mbufs et en-tête de transport
contigu, sommes TCP/UDP déjà faites en sortie ou déléguées (`M_CKSUMMED`), appels
concurrents, rejet par retour NULL (test `drop-echo`).

## Construction et chargement

    sh build.sh                      # MIPSpro, -64 -G 0, options IP30
    ml ld -v -c pfproto.o -p pfproto # root ; crée /hw/pfproto (0644)
    cat /hw/pfproto
    echo "drop-echo 1" > /hw/pfproto # root ; test de rejet
    ml list                          # id du module
    ml unld ID ; sleep 2 ; ml unld ID  # 1er : détache (EBUSY), 2e : décharge
