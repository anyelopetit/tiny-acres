# Jugar en línea

La finca funciona siempre sin conexión. En **Amigos → Activar** el jugador crea una cuenta anónima. Desde ahí la finca se copia a la nube, se añaden amigos por código y se visitan sus fincas.

## Qué hace

- **Copia en la nube.** Se sube unos segundos después de guardar en el teléfono. Si otro teléfono guardó antes, el juego pregunta con cuál seguir y aparta la otra: en el teléfono como `farm.json.antes-nube` y en el servidor en `backups`, que guarda las cinco últimas. Se recuperan con `backup_list` y `backup_restore`; falta la pantalla.
- **Otro teléfono.** «Usar mi finca en otro teléfono» da un código secreto de un solo uso que caduca a los 15 minutos. Sin ese código ni el teléfono original no se recupera la cuenta anónima.
- **Borrar la cuenta.** `account_delete` borra finca, copias, amigos, riegos y el acceso de todos sus teléfonos. Falta la pantalla.
- **Visitas.** Solo entre amigos aceptados. El servidor entrega lo que se ve al pasear; el oro, la mochila y las semillas no salen.
- **En directo.** Quien visita y el dueño se ven caminar y trabajar. Los cambios del dueño aparecen sin salir de la visita.
- **Riego.** Cinco por amigo y día (UTC), validados en el servidor. El cultivo crece desde el momento del riego aunque el dueño no esté.

La finca la calcula el teléfono, así que un jugador podría alterar la suya. Antes de abrir mercado o clasificación, el servidor tiene que validar las órdenes.

## Activar el servicio

Hecho el 30 de diciembre de 2026, salvo el paso 3. Las migraciones nuevas se aplican con `supabase db push --remote`. `20261231120000_accounts.sql` está pendiente de aplicar, después de `20261231000000` y `20261231010000`, que están en el PR #29.

1. Crear un proyecto en [Supabase](https://supabase.com/dashboard).
2. En Authentication, activar las cuentas anónimas (*Anonymous sign-ins*).
3. En Realtime → Settings, desactivar *Allow public access*.
4. Desde la raíz del repositorio, aplicar las migraciones:

   ```sh
   supabase login
   supabase link --project-ref REFERENCIA
   supabase db push
   ```

5. Copiar en `project.godot` la URL (`tiny_acres/supabase_url`) y la clave publicable (`tiny_acres/supabase_key`). Las dos son públicas. La clave secreta o `service_role` nunca va en la app ni en el repositorio.

## Piezas

| Archivo | Función |
|---|---|
| `net.gd` | Cuenta, llamadas, copia en la nube y validación de fincas ajenas |
| `online.gd` | Panel de amigos, riegos recibidos y paso a la visita |
| `visit.gd` | Finca de un amigo, sobre `campaign.gd` |
| `live.gd` | Canal en directo y granjeros de los demás |
| `supabase/migrations` | Tablas, funciones y permisos |

## Pruebas

Necesitan Postgres y Deno. No usan la red ni un proyecto real.

```sh
supabase/run_tests.sh
supabase/run_tests.sh "$G" --script tests/friends.gd
```

La primera comprueba las reglas del servidor. La segunda juega con dos personas y un segundo teléfono. `supabase/tests_server.ts` sustituye a Supabase y ejecuta las migraciones en un Postgres temporal; para probar el servicio real, ejecutar `"$G" --script tests/friends.gd` sin el script de Supabase (crea cuentas anónimas de prueba).

# Avisos de cosecha y de energía

Al regar o despejar por primera vez el teléfono pide permiso para notificar. Al salir del juego, `notice.gd` programa un aviso por cada grupo de cultivos que madura a la vez y otro para cuando la energía vuelva a estar completa; al volver, los quita. No hace falta servidor. En Android los cultivos cortos pueden retrasarse unos minutos y los largos hasta una hora, y un reinicio del teléfono borra los avisos pendientes.

## Android

El código nativo es `android/Harvest.java` y se incluye con la plantilla de Gradle:

```sh
GODOT="$G" tools/android.sh build/tiny.apk
```

Cada push compila el APK en GitHub Actions y prueba el aviso en un emulador (`tools/android_notice.sh`).

## iPhone

El código nativo es `ios/plugins/harvest/Harvest.mm`. `notice.gd` deja la petición de permiso y el plan en `user://` y ese código los pasa al sistema.

```sh
GODOT="$G" tools/ios.sh
```

Compila los avisos y crea `build/ios/TinyAcres.xcodeproj`. Para instalarlo, abrirlo en Xcode, elegir el equipo en Signing & Capabilities y ejecutar con el iPhone conectado. Con un Apple ID gratuito caduca a los 7 días y se reinstala igual, sin borrar la app para conservar la partida.

La plantilla de Godot 4.5.1 para el simulador solo trae x86_64, así que el juego completo no arranca en los simuladores arm64: hay que probarlo en un iPhone.
