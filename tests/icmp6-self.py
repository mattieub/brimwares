# icmp6-self.py : toutes les 3 s pendant DUREE s, UDP IPv6 connecté vers un
# port fermé d octane ; note si le « port injoignable » ICMPv6 d IRIX parvient
# au socket (ConnectionRefusedError) ou non. Essai PF actif / inactif.
import socket, sys, time
end = time.time() + int(sys.argv[1] if len(sys.argv) > 1 else 1200)
prev = None
while time.time() < end:
    s = socket.socket(socket.AF_INET6, socket.SOCK_DGRAM)
    s.connect(("::1", 9997)); s.settimeout(2)
    try:
        s.send(b"pf-irix"); s.recv(100); st = "réponse"
    except ConnectionRefusedError:
        st = "refusé (ICMPv6 reçu)"
    except Exception as e:
        st = e.__class__.__name__
    s.close()
    if st != prev:
        print(time.strftime("%H:%M:%S"), st, flush=True); prev = st
    time.sleep(1)
