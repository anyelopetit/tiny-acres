extends Node
signal authenticated(account:String)
signal failed(note:String)
var origin:=str(ProjectSettings.get_setting("tiny_acres/auth_origin",""))
var verifier:=""
var request:HTTPRequest
var browser:Callable=OS.shell_open

func cancel():
	verifier=""
	if is_instance_valid(request):
		request.cancel_request()
		request.queue_free()
		request=null

func start(provider:String)->bool:
	cancel()
	if provider not in ["google","facebook"] or not origin.begins_with("https://") or origin.contains("@"):
		failed.emit("Acceso sin configurar. Puedes jugar como invitado.")
		return false
	verifier=Crypto.new().generate_random_bytes(32).hex_encode()
	var url:=origin.trim_suffix("/")+"/start/"+provider+"?challenge="+verifier.sha256_text()
	if browser.call(url)!=OK:
		cancel()
		failed.emit("No se pudo abrir el navegador.")
		return false
	return true

func redeem(code:String):
	if verifier.is_empty() or is_instance_valid(request): return
	if code.length()!=8 or not code.is_valid_int():
		failed.emit("Escribe los ocho números del navegador.")
		return
	request=HTTPRequest.new()
	request.timeout=12
	request.max_redirects=0
	request.body_size_limit=1024
	add_child(request)
	request.request_completed.connect(complete.bind(request))
	var payload:=JSON.stringify({"verifier":verifier,"code":code})
	if request.request(origin.trim_suffix("/")+"/redeem",["Content-Type: application/json"],HTTPClient.METHOD_POST,payload)!=OK:
		cancel()
		failed.emit("No se pudo conectar. Inténtalo de nuevo.")

func complete(result:int,status:int,_headers:PackedStringArray,body:PackedByteArray,source:HTTPRequest):
	if request!=source or verifier.is_empty(): return
	request.queue_free()
	request=null
	if status==403:
		failed.emit("Código incorrecto. Revisa el navegador.")
		return
	cancel()
	var json:=JSON.new()
	if result==HTTPRequest.RESULT_SUCCESS and status==200 and json.parse(body.get_string_from_utf8())==OK and json.data is Dictionary:
		var account:String=str(json.data.get("account",""))
		if account.length()==64 and account.is_valid_hex_number(false) and not account.begins_with("-") and not account.begins_with("+"):
			authenticated.emit(account)
			return
	failed.emit("Acceso fallido o caducado. Vuelve a empezar.")
