# Activar Google y Facebook en Tiny Acres

La aplicación funciona como invitado sin conexión. Para activar el acceso externo se necesitan aplicaciones de proveedor y un servidor HTTPS. La copia en la nube y los amigos usan otra cuenta, independiente de este acceso ([Jugar en línea](JUGAR_EN_LINEA.md)). Cada identidad abre una campaña local independiente. El identificador recibido no es un token para autorizar operaciones en un servidor. El vestuario y los ajustes siguen siendo del dispositivo.

## Prompt para Claude

> Ayúdame a configurar y probar el inicio de sesión real de Tiny Acres en https://github.com/anyelopetit/tiny-acres. Lee primero server/oauth.mjs, server/oauth.test.mjs, auth.gd, boot.gd, project.godot, export_presets.cfg y este documento. El cliente usa Godot 4.5.1. Ya hay un intermediario OAuth de Node.js. No sustituyas la arquitectura ni cambies las reglas de la granja.
>
> Quiero empezar en modo de pruebas con mi esposa y conmigo. Propón primero un alojamiento HTTPS de bajo coste con una sola instancia siempre activa y un dominio estable. Dime el coste y pídeme aprobación antes de contratar o publicar recursos. Guíame en pasos breves para crear un proyecto de Google Cloud, la pantalla de consentimiento, un cliente OAuth web y una app de Meta con Facebook Login para web. Verifica la documentación oficial vigente de cada proveedor, los permisos mínimos, los roles de prueba y los requisitos de privacidad y eliminación de datos. No inventes políticas, dominios ni datos de contacto.
>
> Usa exactamente las rutas y variables de la sección de despliegue. Nunca me pidas que pegue secretos, tokens o códigos en el chat. Indícame dónde introducirlos directamente en el gestor de secretos del proveedor. Revisa que ni el proxy ni la plataforma registren códigos, cookies, parámetros de callback o credenciales. Antes de activar, valida que las peticiones de intercambio y consulta de perfil sean compatibles con las versiones elegidas y que los botones cumplan las guías de marca.
>
> Despliega solo con mi autorización. Configura en Godot únicamente el origen HTTPS público. Prueba cada proveedor en Android e iOS, primero con mi cuenta y luego con la de mi esposa. Comprueba cancelación, regreso al juego, código caducado o repetido, separación de cuentas, reapertura del guardado y acceso de invitado sin red. Separa en el informe lo que probaste en dispositivos de lo que solo se simuló. No prometas sincronización ni multijugador. Antes de publicar en App Store revisa si hace falta añadir Iniciar sesión con Apple. No hagas commits ni push sin pedírmelos.

## Despliegue

- Ejecutar `node server/oauth.mjs` con Node 24. No requiere paquetes adicionales. El proceso escucha en `HOST` (por defecto 127.0.0.1) y `PORT` (por defecto 8080). Para un contenedor configurar HOST según el proveedor. Usar HTTPS en el proxy, limitar peticiones y tamaño de cuerpo y desactivar registros sensibles.
- `PUBLIC_ORIGIN` debe ser un origen HTTPS sin ruta ni barra final. Ejemplo ficticio `https://auth.example.org`. Copiar solo este valor público en `tiny_acres/auth_origin` de project.godot antes de exportar. No configurar un dominio ficticio en la aplicación.
- Google requiere `GOOGLE_CLIENT_ID` y `GOOGLE_CLIENT_SECRET`. Registrar como URI exacta de retorno `https://auth.example.org/callback/google` sustituyendo el origen. Se solicita openid para obtener el identificador de cuenta.
- Meta requiere `FACEBOOK_APP_ID`, `FACEBOOK_APP_SECRET` y `FACEBOOK_GRAPH_VERSION` en formato vN.N con una versión admitida por la app. Registrar `https://auth.example.org/callback/facebook` con el mismo reemplazo. Se solicita public_profile y se consulta solo id.
- Los secretos se inyectan como variables únicamente en el servidor. Los directorios server y tests no se empaquetan. Las solicitudes de acceso duran cinco minutos. El navegador muestra un código válido por dos minutos, de un solo uso, ligado al intento iniciado en Godot. Tras cinco intentos fallidos hay que reiniciar. El servidor guarda los intentos en memoria. Reiniciar o cambiar de instancia los invalida. Si el sistema cierra el juego durante el acceso hay que empezar de nuevo.
- Esta primera versión no conserva una sesión de proveedor al cerrar la app. No usar el identificador de la partida para autorizar futuras funciones sociales. Requerirán sesiones y controles de acceso del lado servidor.

## Pruebas locales

Ejecutar `node --test server/oauth.test.mjs`. Los proveedores son dobles de prueba y el servidor HTTP escucha en localhost. Con el proyecto importado en Godot, crear build/ y ejecutar `godot --script tests/entry.gd --quit-after 350`. Verificar la línea PASS y la ausencia de errores. El reloj avanza solo en la prueba. La campaña real usa el reloj normal.

[Google OAuth web](https://developers.google.com/identity/protocols/oauth2/web-server) · [Meta Facebook Login](https://developers.facebook.com/docs/facebook-login/guides/advanced/manual-flow/)
