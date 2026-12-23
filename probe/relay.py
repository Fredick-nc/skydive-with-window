import socket, threading
def pump(a, b):
    try:
        while d := a.recv(65536): b.sendall(d)
    except OSError: pass
    for s in (a, b):
        try: s.shutdown(2)
        except OSError: pass
l = socket.create_server(("127.0.0.1", 5901))
while True:
    c, _ = l.accept(); s = socket.create_connection(("127.0.0.1", 5900))
    for p in ((c, s), (s, c)): threading.Thread(target=pump, args=p, daemon=True).start()
