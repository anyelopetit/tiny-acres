# Cuentas: diseño para cerrar el issue #14

Propuesta del 30 de diciembre de 2026 sobre `main` (`3859690`). La parte del servidor está en `supabase/migrations/20261231120000_accounts.sql`, probada en local y sin aplicar al servicio. El resto no está programado. Parte del Supabase que ya funciona ([Jugar en línea](JUGAR_EN_LINEA.md)); no lo sustituye.

## Qué falta

| Hueco | Consecuencia |
|---|---|
| La cuenta es anónima | Si se pierde el teléfono sin haber pedido antes un código, la finca no se recupera |
| Google y Facebook usan otro servidor (`server/oauth.mjs`), sin relación con la copia en la nube | Entrar con Google no recupera la finca |
| El servidor guarda una sola copia apartada (`players.previous`) | Un segundo conflicto borra la primera, y el juego no ofrece recuperarla |
| El código para otro teléfono no caduca | Uno olvidado sigue abriendo la finca |
| No se puede borrar la cuenta | Borrar el usuario de acceso deja la finca en la base de datos |

## Decisión

**Una sola cuenta: la de Supabase.** El invitado empieza igual que ahora. En Amigos aparece «Proteger mi finca», que añade Google a su misma cuenta anónima. Supabase admite este paso y conserva los datos. En otro teléfono, «Ya tengo finca» entra con Google y la descarga.

`auth.gd` y `server/oauth.mjs` dejan de hacer falta, y con ellos el alojamiento aparte que pedían. Facebook se deja para después: exige otra app y otra revisión. Para publicar en iPhone hay que revisar si Apple exige añadir su propio acceso.

## Cambios

1. **Servidor**, en una migración nueva:
   - Tabla `backups` con las cinco últimas copias apartadas de cada jugador. Copia ahí `players.previous`; la columna se conserva sin uso para poder volver atrás.
   - `backup_list` y `backup_restore`. Restaurar aparta primero la finca actual. Nunca suma saldos.
   - El código de otro teléfono caduca a los 15 minutos.
   - `account_delete` borra jugador, amistades, riegos, copias y todos sus accesos.
2. **Cliente** (`net.gd`): proteger, entrar, recuperar una copia y borrar la cuenta. El regreso del navegador al juego se prueba primero en Android y iPhone, porque es la parte menos segura.
3. **Pantallas** (`ui/social.gd`, del PR #29): se hacen después de unirlo.

Se mantiene el envío de la finca completa en lugar de los cambios por sector que pide el issue. Ya hay reintento sin duplicados y control de versión, y una finca no puede pasar de 400 kB. Conviene cambiar esa casilla del issue.

## Casos que hay que probar

- Proteger una finca con progreso y recuperarla en otro teléfono, sin código.
- Entrar con un Google que ya tiene otra finca: se elige una y la otra queda en copias.
- Dos conflictos seguidos: se recuperan las dos copias.
- Cosechar sin conexión, reconectar dos veces: una sola cosecha.
- Dos cuentas: ninguna lee las copias de la otra.
- Código caducado, sesión caducada y cancelar en el navegador.
- Borrar la cuenta desde un teléfono con otro enlazado.

## Antes de repartir la beta

- El plan gratuito pausa el proyecto tras una semana sin actividad y no incluye copias de seguridad automáticas ([precios](https://supabase.com/pricing)).
- Las cuentas anónimas tienen un límite de 30 por hora y dirección IP ([documentación](https://supabase.com/docs/guides/auth/auth-anonymous)).
- Falta desactivar *Allow public access* en Realtime.
- Google necesita un cliente OAuth en Google Cloud y activar *Manual linking* en Supabase ([documentación](https://supabase.com/docs/guides/auth/auth-anonymous/convert)). El secreto se escribe solo en el panel de Supabase.
