extends RefCounted

const PAGE = "<meta name=viewport content='width=device-width'><body style='background:#111;color:#fff;font:24px sans-serif;text-align:center'><h2>Shared Night</h2><p><a style='color:#f48' href='/spark'>Launch fireworks</a></p><p><a style='color:#4ee' href='/fire'>Big moment</a></p>"
var server = TCPServer.new()
var waiting = []

func start():
	if not server.is_listening() and server.listen(8910) != OK:
		return "Party mode couldn't start."
	var ip = "your-computer-ip"
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10."):
			ip = a
	return "Friends on your Wi-Fi can open http://%s:8910" % ip

func poll():
	if server.is_connection_available():
		waiting.append(server.take_connection())
	for c in waiting:
		c.poll()
		if c.get_status() == StreamPeerTCP.STATUS_CONNECTED and c.get_available_bytes() > 0:
			var request = c.get_utf8_string(c.get_available_bytes())
			var body = PAGE.to_utf8_buffer()
			c.put_data(("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.size()).to_utf8_buffer())
			c.put_data(body)
			waiting.erase(c)
			if request.begins_with("GET /fire"):
				return "fire"
			if request.begins_with("GET /spark"):
				return "spark"
			return ""
	return ""
