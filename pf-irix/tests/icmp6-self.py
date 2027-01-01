# icmp6-self.py: every 3 s for DURATION s, connected IPv6 UDP to a closed
# port of the local host; notes whether the ICMPv6 "port unreachable" of
# IRIX reaches the socket (ConnectionRefusedError) or not.  Run with PF on
# and off.
import socket, sys, time
end = time.time() + int(sys.argv[1] if len(sys.argv) > 1 else 1200)
prev = None
while time.time() < end:
    s = socket.socket(socket.AF_INET6, socket.SOCK_DGRAM)
    s.connect(("::1", 9997)); s.settimeout(2)
    try:
        s.send(b"pf-irix"); s.recv(100); st = "reply"
    except ConnectionRefusedError:
        st = "refused (ICMPv6 received)"
    except Exception as e:
        st = e.__class__.__name__
    s.close()
    if st != prev:
        print(time.strftime("%H:%M:%S"), st, flush=True); prev = st
    time.sleep(1)
