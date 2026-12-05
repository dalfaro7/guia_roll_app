# ReservasARC en Roll de Guías

La interfaz de administración se abre en `/reservasarc/reservations`. Usa la sesión
de Roll de Guías y exige el rol Administrador. Las tablas `reservas_arc_*`
viven en la base primaria de Rails.

## API de Jarvis

Configurar `RESERVAS_ARC_JARVIS_TOKEN` como secreto tanto en Rails como en el
cliente autorizado. Cada solicitud lleva `Authorization: Bearer <token>`.
El secreto debe ser independiente de las credenciales del MCP y de los usuarios.

- `GET /api/reservasarc/v1/reservations` admite `reference`, `tour_date`
  (AAAA-MM-DD), `limit` y `offset`. Para buscar por la clave técnica, enviar
  `channel` junto con `reference`. Una búsqueda sin coincidencias devuelve
  `{"reservations":[]}`.
- `GET /api/reservasarc/v1/reservations/:id` devuelve la reserva.
- `GET /api/reservasarc/v1/reservations/:id/history` devuelve sus eventos
  ordenados por fecha e ID. Admite `limit` y `offset`.
- `POST /api/reservasarc/v1/reservations` recibe un `event_key` estable y un objeto
  `reservation` con `channel`, `reference` y los campos confirmados por la fuente.
  Un reintento con la misma clave y los mismos datos reutiliza el resultado.
  Las referencias incompatibles o ambiguas y la reutilización de una clave con
  datos distintos devuelven 409 para revisión humana.

### Correspondencia con el MCP

Las rutas de esta tabla son relativas a `/api/reservasarc/v1`.

| Herramienta del MCP | Operación en Rails |
| --- | --- |
| `get_reservation` | `GET /reservations?channel=...&reference=...` |
| `find_reservations_by_reference` | `GET /reservations?reference=...` |
| `list_reservations` | `GET /reservations?tour_date=...` |
| `upsert_reservation` | `POST /reservations`, con `event_key` y `reservation` |
| `get_history` | `GET /reservations/:id/history` |
| `record_event` | `POST /reservations/:reservation_id/events`, con `kind`, `event_key`, `occurred_at` ISO 8601 y `payload` |
| `list_open_incidents` | `GET /incidents` |
| `record_incident` | `POST /incidents`, con `reservation_id`, `incident_key`, `priority` y `details` |
| `resolve_incident` | `PATCH /incidents/:id/resolve`, con `evidence` |
| `check_processed_email` | `GET /processed_emails?mailbox=...&message_id=...&process=...` |
| `mark_processed_email` | `POST /processed_emails`, con `mailbox`, `message_id`, `process` y `reservation_id` si corresponde |
| `record_audit` | `POST /audits`, con `run_key`, `tour_date` y `summary` |
| `record_execution` | `POST /executions`, con `run_key`, `process`, `status` y `details` |
| `get_active_protocol` | `GET /protocol`. Si `protocol` es nulo, detener el flujo |
| `get_mappings` | `GET /mappings`, con `limit` y `offset` |

El respaldo confirma actividad histórica en reservas, eventos, incidencias,
auditorías, correos procesados y ejecuciones. El protocolo describe las
consultas de configuración y el flujo de conciliación. La existencia de un
endpoint o de una tabla no confirma que la instancia actual de Jarvis lo haya
invocado recientemente. La prueba automatizada usa un cliente de ensayo por
HTTP contra Puma y PostgreSQL locales. La validación con el runtime de Jarvis
requiere una instancia de prueba de Jarvis con acceso a un endpoint de ensayo
autorizado.

## Ensayo verificado

El 5 de diciembre de 2026 se ensayó una copia real de las ocho tablas de
ReservasARC en PostgreSQL aislado en WSL. La primera ejecución importó 996
filas y la segunda insertó cero. La comparación de todas las filas antes y
después de repetir incluyó claves, relaciones, fechas y contenido.

| Tabla | Filas |
| --- | ---: |
| Reservas | 147 |
| Eventos de reserva | 194 |
| Incidencias | 56 |
| Auditorías | 9 |
| Correos procesados | 17 |
| Ejecuciones | 572 |
| Versiones del protocolo | 1 |
| Equivalencias del catálogo | 0 |

Estas cifras describen el ensayo. Para el corte se usan los conteos del
respaldo final.

## Preparar la integración de Jarvis

1. En un ambiente de pruebas de Roll de Guías, aplicar el esquema y cargar un
   respaldo restaurado. Usar un secreto de prueba en `RESERVAS_ARC_JARVIS_TOKEN`
   y en el almacén de credenciales del cliente. Mantener el secreto fuera del
   código, los comandos guardados y los logs.
2. Configurar la URL base del ambiente de pruebas en el cliente de Jarvis.
   Probar búsqueda por referencia comercial, voucher PEEK y Booking de Agenda,
   búsqueda vacía, lectura del historial, acceso sin credenciales y escritura con
   una clave de evento estable. Verificar que repetir el envío conserve el ID y
   que un caso ambiguo devuelva 409.
3. Ante un error de transporte, reintentar con la misma clave y el mismo
   contenido. Un 409 se deja en revisión humana con su evidencia. Un 401 exige
   revisar el secreto antes de reintentar. Solo marcar un correo procesado
   cuando todos sus resultados estén persistidos y se puedan releer.
4. En la instancia de prueba de Jarvis, adaptar cada flujo de la tabla y
   ejecutar una prueba completa de creación, modificación, atención,
   cancelación y auditoría. Revisar qué herramientas invoca cada flujo y
   guardar sus resultados sin datos de clientes. Verificar especialmente que
   una respuesta parcial no se marque como procesada y que un reintento
   conserve su clave. Cambiar el destino real solo después de validar estos
   flujos. Mantener un solo destino de escritura durante el piloto.

## Corte del historial y activación

Ejecutar estos pasos durante una ventana acordada. Registrar quién autoriza el
corte, quién verifica la base y quién cambia el destino de Jarvis.

1. Pausar las escrituras de Jarvis y otros procesos del legado. Registrar la
   última ejecución y el último correo procesado. Tomar un respaldo final de
   ReservasARC y verificar su restauración en una base aislada llamada
   `reservasarc`. Registrar conteos, hora y huella del respaldo. Respaldar
   también la base destino de Roll de Guías antes de aplicar cambios.
2. Aplicar `bin/rails db:migrate` en Roll de Guías. Mantener desactivada la
   escritura de Jarvis mientras se carga el historial. Con
   `RESERVAS_ARC_LEGACY_DATABASE_URL` apuntando a la copia restaurada con
   acceso de lectura, ejecutar `bin/rails reservasarc:import_legacy`.
3. Guardar los conteos por tabla y compararlos con el respaldo final. Repetir
   la importación y exigir cero inserciones en las ocho tablas. Confirmar que
   se preservan las relaciones de los eventos e incidencias con sus reservas
   y que referencias representativas devuelven el historial esperado. Una
   colisión con contenido distinto revierte todo el lote y detiene el corte.
4. Configurar el secreto de producción y conectar a Jarvis únicamente después
   de aprobar la verificación. Empezar con lecturas y un lote controlado de
   escrituras. Comparar las reservas y eventos antes y después de un reintento.
5. Conciliar el hueco desde el último correo confirmado, con solapamiento.
   Buscar las referencias antes de cada alta, mantener los casos ambiguos
   pendientes y priorizar cancelaciones y cambios próximos a operar.

## Si el corte se interrumpe

Antes de habilitar escrituras en Rails, conservar el legado como punto de
retorno respaldado y revisar la causa. Si Rails ya recibió escrituras, pausar
Jarvis, exportar y conciliar lo recibido desde el corte antes de volver a
habilitar el legado. Conservar los IDs y las claves de evento. Evitar revertir
la migración de tablas como forma de volver atrás una vez cargado el historial,
porque eliminaría las tablas de ReservasARC.

## Prueba local

Con las gemas instaladas, Ruby 3.3.10 y las herramientas de PostgreSQL en un
entorno Linux o WSL, ejecutar `bash test/reservas_arc/verify.sh` desde la raíz.
La prueba usa datos ficticios, PostgreSQL temporal en el puerto local 55472
y Puma en el 55474. El cliente de ensayo verifica autenticación, lecturas,
escrituras, reintentos y conflictos por HTTP.
