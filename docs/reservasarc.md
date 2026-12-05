# ReservasARC en Roll de Guías

La interfaz de administración se abre en `/reservasarc/reservations`. Usa la sesión
de Roll de Guías y exige el rol Administrador. Las tablas `reservas_arc_*`
viven en la base primaria de Rails.

## API de Jarvis

Configurar `RESERVAS_ARC_JARVIS_TOKEN` como secreto tanto en Rails como en el
cliente autorizado. Cada solicitud lleva `Authorization: Bearer <token>`.
El secreto debe ser independiente de las credenciales del MCP y de los usuarios.

- `GET /api/reservasarc/v1/reservations` admite `reference`, `tour_date`
  (AAAA-MM-DD), `limit` y `offset`. Una búsqueda sin coincidencias devuelve
  `{"reservations":[]}`.
- `GET /api/reservasarc/v1/reservations/:id` devuelve la reserva.
- `GET /api/reservasarc/v1/reservations/:id/history` devuelve sus eventos
  ordenados por fecha e ID. Admite `limit` y `offset`.
- `POST /api/reservasarc/v1/reservations` recibe un `event_key` estable y un objeto
  `reservation` con `channel`, `reference` y los campos confirmados por la fuente.
  Un reintento con la misma clave y los mismos datos reutiliza el resultado.
  Las referencias incompatibles o ambiguas y la reutilización de una clave con
  datos distintos devuelven 409 para revisión humana.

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
4. La API de este PR cubre reservas e historial asociado a sus escrituras.
   Antes de desactivar el MCP, inventariar los flujos de Jarvis que todavía
   registran por separado incidencias, eventos, correos procesados, auditorías
   y ejecuciones, o leen protocolo y mappings. Migrar y probar esos flujos o
   mantenerlos en pausa hasta que tengan un destino compatible. Evitar
   escrituras simultáneas en el legado y en Rails durante el piloto.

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
La prueba usa una instancia temporal en el puerto local 55472, con datos ficticios.
