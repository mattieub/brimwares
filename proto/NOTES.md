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
