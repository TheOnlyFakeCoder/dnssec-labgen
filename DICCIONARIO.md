# Diccionario tecnico - dnssec-labgen

Diccionario de las partes, conceptos, archivos y comandos que forman el
generador y el laboratorio DNSSEC.

Indice:

1. [Conceptos DNSSEC](#1-conceptos-dnssec)
2. [Conceptos del generador](#2-conceptos-del-generador)
3. [Manifiesto `lab.conf`](#3-manifiesto-labconf)
4. [Comandos de `dnssec-labgen`](#4-comandos-de-dnssec-labgen)
5. [Opciones de `generate`](#5-opciones-de-generate)
6. [Algoritmos](#6-algoritmos)
7. [Negacion de existencia](#7-negacion-de-existencia)
8. [Malas configuraciones](#8-malas-configuraciones)
9. [Presets](#9-presets)
10. [Modulos Rust](#10-modulos-rust)
11. [Scripts del laboratorio](#11-scripts-del-laboratorio)
12. [Comandos de `dnssec-lab.sh`](#12-comandos-de-dnssec-labsh)
13. [Archivos generados](#13-archivos-generados)
14. [Red, IPs y namespace](#14-red-ips-y-namespace)
15. [Mensajes de error](#15-mensajes-de-error)
16. [Flujo completo](#16-flujo-completo)

## 1. Conceptos DNSSEC

**AD (Authenticated Data)**
Bit de la respuesta DNS que indica que el recursivo valido criptograficamente los
datos. Un validador lo pone en `1` solo si toda la cadena de confianza es valida.

**Bogus**
Estado de una zona o respuesta que deberia ser segura pero falla la validacion:
firma vencida, firma futura, DS incorrecto, datos manipulados, etc. El recursivo
validador responde `SERVFAIL`.

**Cadena de confianza**
Secuencia raiz -> TLD -> hijo donde cada padre publica el DS del hijo. El
recursivo confia en la raiz mediante un trust anchor.

**Delegacion**
Punto donde una zona padre delega una subzona a otro servidor. Se representa con
registros `NS` y, si la hija es segura, tambien con un `DS`.

**Delegacion insegura**
Delegacion sin `DS`. El validador no puede validar DNSSEC en esa rama y responde
con `AD=0`.

**DNSKEY**
Clave publica de una zona. En el laboratorio cada zona firmada usa un KSK y un
ZSK.

**DS (Delegation Signer)**
Huella criptografica de la clave KSK de una zona hija, publicada en la zona padre.
Es el eslabon que une padre e hijo en la cadena de confianza.

**Glue**
Registros `A`/`AAAA` que acompanan a una delegacion `NS` para indicar la IP del
servidor de nombres de la hija.

**KSK (Key Signing Key)**
Clave que firma el RRSet DNSKEY de la zona. Su huella se publica como DS en el
padre.

**NS (Name Server)**
Registro que indica los servidores autoritativos de una zona.

**NSEC**
Metodo de negacion de existencia que publica los nombres existentes en orden. Un
validador puede demostrar que un nombre no existe y, ademas, permite enumerar la
zona mediante zone walking.

**NSEC3**
Metodo de negacion que publica hashes de los nombres. No permite zone walking
directo. Usa `salt` e iteraciones.

**RRSIG**
Firma digital de un RRSet. Incluye fechas de inicio y fin, algoritmo, key tag y
zona firmante.

**SOA (Start of Authority)**
Registro inicial de una zona con serial, refresco, reintento, expiracion y TTL
minimo.

**SERVFAIL**
Respuesta de error del recursivo cuando los datos no se pueden validar.

**Trust anchor**
Clave o DS en el que el recursivo confia directamente. En el laboratorio es el
KSK de la raiz, escrito en `recursive-secure/trust-anchors.conf`.

**TTL**
Tiempo de vida de un registro en cache.

**Zone walking**
Enumeracion de todos los nombres de una zona usando la cadena NSEC.

**ZSK (Zone Signing Key)**
Clave que firma los RRSet normales de la zona.

## 2. Conceptos del generador

**Arbol**
Conjunto de zonas generado desde un manifiesto. Incluye raiz, TLD, hijos y las
relaciones padre-hijo.

**Directorio de zona**
Nombre interno de la carpeta de una zona, por ejemplo `alpha` o `root`. Es el
campo `nombre` de `lab.conf`.

**Hijo explicito**
Zona definida manualmente con `--child`, en lugar de usar la lista automatica de
nombres.

**IP pool**
Asignador de direcciones dentro del prefijo `/24`. Empieza en `--ip-start`, evita
`.0`, `.100`, `.101` y `.255`, y falla si se agota.

**Manifiesto**
Archivo de texto `lab.conf` que describe todas las zonas. Es la entrada del
laboratorio.

**Nombre de zona (FQDN)**
Nombre DNS completo de la zona, por ejemplo `alpha.signed.` o `.`.

**Preset**
Configuracion predefinida que arma un arbol concreto: `basic`, `activity3` o
`full`.

**Raiz**
Zona `.`, siempre llamada `root` en el manifiesto.

**TLD**
Zona de primer nivel del laboratorio, por ejemplo `signed.`, `test.` o
`unsigned.`.

## 3. Manifiesto `lab.conf`

Formato: nueve campos separados por `|`.

```text
nombre|zona|ip|padre|firmar|negacion|algoritmo|ds_en_padre|mal_config
```

**nombre**
Nombre del directorio de la zona. Ejemplo: `alpha`.

**zona**
Nombre DNS completo. Ejemplo: `alpha.signed.` o `.`.

**ip**
Direccion IPv4 del servidor autoritativo de esa zona.

**padre**
Campo `nombre` de la zona padre. Vacio solo para la raiz.

**firmar**
`yes` si la zona se firma con DNSSEC; `no` si es insegura.

**negacion**
Modo de negacion: `none`, `nsec` o `nsec3:SALT[:ITER]`.

**algoritmo**
Algoritmo de firma, por ejemplo `ECDSAP256SHA256`. Usa `none` si la zona no se
firma.

**ds_en_padre**
`na` para la raiz, `yes` si el padre publica DS, `no` si es delegacion insegura.

**mal_config**
`none`, `expired`, `future`, `alg`, `nods`, `badds` o `tamper`.

Ejemplo:

```text
root|.|172.40.0.10||yes|nsec3:A1B2C3D4|ECDSAP256SHA256|na|none
signed|signed.|172.40.0.11|root|yes|nsec3:A1B2C3D4|ECDSAP256SHA256|yes|none
alpha|alpha.signed.|172.40.0.12|signed|yes|nsec3:A1B2C3D4|ECDSAP256SHA256|yes|none
```

## 4. Comandos de `dnssec-labgen`

**`generate`**
Genera un manifiesto, un JSON o un laboratorio completo. Es el comando principal.

**`options`**
Muestra algoritmos, modos de negacion, malas configuraciones y presets
disponibles.

**`validate <archivo>`**
Lee un `lab.conf`, valida el arbol y muestra un resumen. Detecta padres
inexistentes, nombres duplicados, IPs duplicadas, combinaciones invalidas y
zonas mal conectadas.

**`plan <archivo>`**
Dibuja el arbol y la cadena de confianza en texto.

**`--help`**
Ayuda general o de un subcomando.

## 5. Opciones de `generate`

**`--domains N`**
Cantidad total de hijos, repartidos en round-robin entre todos los TLD.

**`--children-per-tld N`**
Cantidad fija de hijos por TLD cuando no se usa `--domains`. Por defecto `3`.

**`--signed-tlds LISTA`**
TLD que se firmaran. Por defecto `signed,test`.

**`--unsigned-tlds LISTA`**
TLD que no se firmaran. Por defecto `unsigned`.

**`--signed-children N`**
Cantidad de hijos firmados dentro de cada TLD firmado normal. Por defecto `2`.

**`--algorithm ALG`**
Algoritmo por defecto para zonas firmadas. Por defecto `ECDSAP256SHA256`.

**`--algorithms LISTA`**
Lista de algoritmos a rotar entre zonas. Acepta `all`.

**`--denial MODO`**
Modo de negacion por defecto. Por defecto `nsec3:A1B2C3D4`.

**`--denials LISTA`**
Lista de modos de negacion a rotar. Acepta `all`.

**`--bad-configs LISTA`**
Malas configuraciones a aplicar. Acepta `all`, `none` o lista separada por comas. Por defecto `expired,alg,nods`.

**`--bad-algorithm ALG`**
Algoritmo usado por `bad=alg`. Por defecto `RSASHA1`.

**`--ip-prefix A.B.C`**
Tres primeros octetos de las IPs. Por defecto `172.40.0`.

**`--ip-start N`**
Ultimo octeto inicial del pool. Por defecto `10`.

**`--root-ip IP`**
IP fija para la raiz.

**`--name-prefix PREFIJO`**
Prefijo para los nombres automaticos de hijos. Vacio por defecto. Ejemplo: `lab`
genera `lab-alpha`.

**`--child SPEC`**
Hijo explicito. Se puede repetir. Claves: `name`, `parent`, `signed`, `alg`,
`denial`, `ds`, `bad`, `ip`.

**`--all-options`**
Activa la matriz completa: todos los algoritmos, tres modos de negacion, las seis
malas configuraciones y suficientes dominios.

**`--preset NOMBRE`**
Usa un preset: `basic`, `activity3` o `full`.

**`--out RUTA`**
Archivo de salida. Usa `-` para stdout. Por defecto `lab.conf`.

**`--format manifest|json`**
Formato de salida.

**`--force`**
Permite sobrescribir archivos existentes.

**`--lab-dir DIR`**
Directorio del laboratorio BIND.

**`--apply`**
Genera el laboratorio completo: instala scripts, crea zonas, firmas, DS y trust
anchor.

**`--dry-run`**
Muestra lo que se haria sin escribir ni ejecutar nada.

## 6. Algoritmos

**`ECDSAP256SHA256` / `13`**
ECDSA P-256 con SHA-256. Recomendado y usado por defecto.

**`ECDSAP384SHA384` / `14`**
ECDSA P-384 con SHA-384.

**`ED25519` / `15`**
EdDSA sobre Curve25519. Claves pequenas y rapidas.

**`ED448` / `16`**
EdDSA sobre Curve448.

**`RSASHA256` / `8`**
RSA con SHA-256.

**`RSASHA512` / `10`**
RSA con SHA-512.

**`RSASHA1` / `5`**
RSA con SHA-1. Obsoleto y no autorizado por RFC 8624. No soporta NSEC3, por eso
el generador usa NSEC en esas zonas.

## 7. Negacion de existencia

**`none`**
Sin DNSSEC. Se usa en zonas inseguras.

**`nsec`**
NSEC. Permite zone walking.

**`nsec3:SALT`**
NSEC3 sin iteraciones extra.

**`nsec3:SALT:ITER`**
NSEC3 con iteraciones. El salt debe ser hexadecimal y de longitud par.

**`all`**
Rota NSEC3, NSEC y NSEC3 con otro salt.

## 8. Malas configuraciones

**`none`**
Sin mala configuracion.

**`expired`**
Firma con fechas de 2020. El validador debe dar bogus/SERVFAIL.

**`future`**
Firma con inicio en 2030. El validador debe rechazarla por `not yet valid`.

**`alg`**
Usa un algoritmo no autorizado, por defecto RSASHA1. La criptografia puede
validar, pero la politica RFC 8624 lo marca.

**`nods`**
Zona firmada pero sin DS en el padre. El validador la trata como insegura
(`AD=0`).

**`badds`**
El padre publica un DS que no corresponde al DNSKEY de la hija. Resultado:
bogus/SERVFAIL.

**`tamper`**
Se altera un registro despues de firmar. La RRSIG queda invalida y el validador
da SERVFAIL.

Por defecto se aplican `expired`, `alg` y `nods` a los hijos del TLD `test`.
Con `--child` se pueden aplicar a cualquier hijo.

## 9. Presets

**`basic`**
Arbol simple con los TLD por defecto y la cantidad normal de hijos.

**`activity3`**
Reproduce el laboratorio de la Actividad 3 v2 con 15 zonas fijas: raiz, signed,
beta, gamma, delta, epsilon, zeta, unsigned, alpha, bravo, charlie, test, expired,
badalg y nodds.

**`full`**
Matriz completa. Equivale a `--all-options`. Con los TLD por defecto genera 28
zonas.

## 10. Modulos Rust

**`src/main.rs`**
Define la CLI con clap, valida argumentos, decide rutas, escribe el manifiesto,
instala scripts y ejecuta el build.

**`src/model.rs`**
Tipos base: `Algorithm`, `Denial`, `DenialKind`, `DsMode`, `BadConfig` y
`ZoneSpec`. Incluye parseo desde texto y serializacion.

**`src/generator.rs`**
Genera el arbol: reparto de dominios, nombres automaticos, pool de IPs, presets,
hijos explicitos y validacion del conjunto de zonas.

**`src/manifest.rs`**
Renderiza y parsea `lab.conf`, genera JSON, dibuja el plan y produce resumenes.

**`src/lab.rs`**
Tiene embebidos los scripts del laboratorio y los instala en `--lab-dir` cuando
se usa `--apply`.

**`Cargo.toml`**
Dependencias: `anyhow`, `clap`, `serde`, `serde_json`.

**`Cargo.lock`**
Versiones exactas de dependencias.

## 11. Scripts del laboratorio

**`dnssec-lab.sh`**
Punto de entrada del laboratorio generado. Orquesta firma, arranque, parada,
tests, reconstruccion y consultas.

**`bin/build-tree.sh`**
Lee `lab.conf` y crea directorios de zonas, archivos de zona, delegaciones,
glue, `named.conf`, configuraciones de recursivos y root hints.

**`bin/sign-zones.sh`**
Genera llaves KSK/ZSK, inserta DNSKEY y DS, firma zonas, aplica malas
configuraciones, crea `dsset-*` y el trust anchor.

**`bin/lab-ns.sh`**
Se ejecuta dentro del network namespace. Asigna IPs a `lo`, arranca todos los
`named` y espera a que respondan. Tambien procesa comandos enviados por
`dnssec-lab.sh`.

**`bin/test-tree.sh`**
Lee `lab.conf` y genera consultas `dig` de verificacion contra autoritativos y
ambos recursivos.

## 12. Comandos de `dnssec-lab.sh`

**`sign`**
Genera llaves si faltan, firma todas las zonas y crea el trust anchor.

**`start`**
Firma si falta algo, levanta el laboratorio en un namespace y ejecuta `test`.

**`stop`**
Detiene el laboratorio.

**`status`**
Muestra si el laboratorio esta activo y los procesos `named`.

**`test`**
Ejecuta consultas DNSSEC contra los servidores del arbol.

**`tamper`**
Elige una zona firmada, altera un registro `A` sin re-firmar, muestra la
diferencia entre el recursivo validador y el que no valida, y restaura la zona.

**`build`**
Ejecuta `build-tree.sh` y luego `sign-zones.sh`. Es lo que usa `--apply`.

**`dig <args>`**
Consulta contra el recursivo validador. Si no se indica `@servidor`, usa
`172.40.0.100`.

**`digsec <args>`**
Consulta contra `172.40.0.100`, el recursivo con validacion.

**`digplain <args>`**
Consulta contra `172.40.0.101`, el recursivo sin validacion.

**`exec <comando>`**
Ejecuta un comando dentro del namespace del laboratorio.

**`logs [servidor]`**
Muestra logs de todos los servidores o de uno concreto.

**`capture`, `analyze`, `audit`**
Comandos opcionales que dependen de scripts adicionales (`capture-run.sh`,
`dns_analyze.py`, `dnssec_audit.py`) no incluidos en la generacion actual.

## 13. Archivos generados

**`lab.conf`**
Manifiesto del arbol.

**`lab.json` / `*.json`**
Salida JSON con metadatos y zonas.

**`<zona>/named.conf`**
Configuracion de BIND para esa zona.

**`<zona>/zones/db.<nombre>`**
Zona base sin firmar.

**`<zona>/zones/db.<nombre>.signed`**
Zona firmada, servida cuando `firmar=yes`.

**`keys/<nombre>/K*`**
Llaves KSK/ZSK generadas por `dnssec-keygen`.

**`.sign/db.<nombre>`**
Archivo temporal usado al firmar: zona base mas DNSKEY y DS.

**`dsset-<zona>`**
DS generado por `dnssec-signzone` para publicar en el padre.

**`.lab-tree`**
Lista de directorios de zonas gestionados por el generador. Sirve para eliminar
zonas viejas al reconstruir.

**`.control/`**
Directorio de comunicacion entre `dnssec-lab.sh` y `lab-ns.sh`.

**`.lab.pid`**
PID del proceso que mantiene vivo el namespace.

**`recursive-secure/trust-anchors.conf`**
Trust anchor de la raiz usado por el recursivo validador.

**`recursive-secure/named.conf`**
Configuracion del recursivo con `dnssec-validation yes`.

**`recursive-insecure/named.conf`**
Configuracion del recursivo con `dnssec-validation no`.

**`recursive-*/zones/db.root.hints`**
Root hints que apuntan al servidor de la raiz del laboratorio.

## 14. Red, IPs y namespace

**Network namespace**
El laboratorio se ejecuta con `unshare -Urn --fork`, creando un namespace de red
y de usuario aislado. No requiere root.

**`lo`**
Interfaz loopback del namespace. Todas las IPs del laboratorio se agregan como
`/32` sobre `lo`.

**`172.40.0.0/24`**
Rango por defecto del laboratorio.

**`172.40.0.10`**
IP por defecto de la raiz cuando `--ip-start 10`.

**`172.40.0.100`**
Recursivo con validacion DNSSEC.

**`172.40.0.101`**
Recursivo sin validacion DNSSEC.

**IPs reservadas**
`.0`, `.100`, `.101` y `.255` no se asignan automaticamente. `.100` y `.101` no
se pueden pedir de forma explicita.

**Puerto 53**
Puerto usado por todos los `named` del namespace.

## 15. Mensajes de error

**`el archivo ... ya existe; use --force`**
El destino ya existe. Agregar `--force` para sobrescribir.

**`--apply requiere --lab-dir`**
Falta indicar el directorio del laboratorio.

**`--apply requiere --format manifest`**
`--apply` no acepta salida JSON porque el build lee `lab.conf`.

**`el padre '...' no existe`**
Un `--child` referencia un padre inexistente.

**`nombre de directorio duplicado`**
Dos zonas usan el mismo `nombre`.

**`nombre de zona duplicado`**
Dos zonas usan el mismo FQDN.

**`IP duplicada`**
Dos zonas comparten IP.

**`IP reservada para el laboratorio`**
Se intento usar `.100`, `.101`, `.0` o `.255`.

**`se agotaron las direcciones IPv4 del prefijo`**
No quedan IPs utiles en el `/24`. Reducir dominios o bajar `--ip-start`.

**`la zona ... usa RSASHA1 con NSEC3`**
Combinacion invalida. RSASHA1 debe usar NSEC.

**`la zona firmada ... no tiene metodo de negacion`**
Una zona con `firmar=yes` debe tener `nsec` o `nsec3`.

**`la zona no firmada ... no debe tener algoritmo`**
Si `firmar=no`, el algoritmo debe ser `none`.

**`la zona no firmada ... no puede tener DS en el padre`**
Una zona insegura no puede declarar DS.

**`ciclo de padres detectado`**
Las relaciones padre-hijo forman un ciclo.

## 16. Flujo completo

1. `dnssec-labgen generate` construye un `Vec<ZoneSpec>`.
2. `manifest::render_manifest` lo convierte en `lab.conf`.
3. Con `--apply`, `lab::install` escribe los scripts embebidos.
4. `dnssec-lab.sh build` ejecuta `build-tree.sh`.
5. `build-tree.sh` crea zonas base, delegaciones, glue y `named.conf`.
6. `sign-zones.sh` genera llaves, firma, inserta DS y crea el trust anchor.
7. `lab-ns.sh` levanta todos los `named` dentro del network namespace.
8. `test-tree.sh` consulta autoridades y recursivos para verificar la cadena.
9. El recursivo validador responde `AD=1` solo en ramas seguras y `SERVFAIL` en
   zonas bogus.
10. `dnssec-lab.sh stop` apaga el namespace y los procesos.
