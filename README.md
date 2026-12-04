# dnssec-labgen

CLI en Rust para generar el arbol DNS/DNSSEC del laboratorio (`lab.conf`) con una
cantidad arbitraria de dominios y todas las variantes trabajadas en las actividades
anteriores: algoritmos, NSEC/NSEC3, DS, delegaciones inseguras y configuraciones
erroneas intencionales.

- Cheatsheet de comandos: [CHEATSHEET.md](CHEATSHEET.md).
- Diccionario tecnico de partes y conceptos: [DICCIONARIO.md](DICCIONARIO.md).

## Compilar e instalar

```bash
cd ~/dnssec-labgen
cargo build --release
./target/release/dnssec-labgen --help

# Opcional: instalar en ~/.cargo/bin
cargo install --path .
```

## Comandos

```text
dnssec-labgen generate   Genera lab.conf o JSON
dnssec-labgen options    Lista algoritmos, negaciones, malas configuraciones y presets
dnssec-labgen validate   Valida un lab.conf existente
dnssec-labgen plan       Dibuja el arbol y la cadena de confianza
```

## Cantidad de dominios

`--domains N` reparte `N` dominios hijos entre los TLD configurados.
`--children-per-tld N` fija la cantidad cuando no se usa `--domains`.
Las IPs se asignan dentro del prefijo /24 indicado por `--ip-prefix`; si se
agotan las direcciones (o se pide una IP reservada como `.100`/`.101`), la
generacion falla en lugar de usar otra subred.

```bash
# 12 dominios hijos repartidos entre signed., test. y unsigned.
./target/release/dnssec-labgen generate --domains 12 --out lab.conf

# 5 hijos por TLD, sin firmar el TLD unsigned.
./target/release/dnssec-labgen generate \
  --children-per-tld 5 \
  --signed-tlds signed,test \
  --unsigned-tlds unsigned \
  --out lab.conf
```

## Algoritmos DNSSEC

Se soportan todos los algoritmos de BIND:

| Algoritmo | Numero | Familia | Politica |
| --- | ---: | --- | --- |
| ECDSAP256SHA256 | 13 | ECDSA | autorizado |
| ECDSAP384SHA384 | 14 | ECDSA | autorizado |
| ED25519 | 15 | EdDSA | autorizado |
| ED448 | 16 | EdDSA | autorizado |
| RSASHA256 | 8 | RSA | autorizado |
| RSASHA512 | 10 | RSA | autorizado |
| RSASHA1 | 5 | RSA | obsoleto/no autorizado RFC 8624 |

RSASHA1 no puede firmar cadenas NSEC3, por lo que el generador usa NSEC en las
zonas que lo seleccionan (incluido `bad=alg`).

```bash
# Un solo algoritmo
./target/release/dnssec-labgen generate --algorithm ED25519 --out lab.conf

# Rotar algoritmos entre los dominios
./target/release/dnssec-labgen generate \
  --algorithms ECDSAP256SHA256,ECDSAP384SHA384,ED25519,ED448,RSASHA256,RSASHA512 \
  --out lab.conf
```

## Negacion de existencia y DS

- `none`: zona insegura, sin DNSSEC.
- `nsec`: NSEC, permite zone walking.
- `nsec3:SALT[:ITER]`: NSEC3 con salt hexadecimal e iteraciones opcionales.
- `--denials ...` rota varios modos; `all` usa NSEC3, NSEC y NSEC3 con otro salt.
- La columna DS se calcula automaticamente: zonas firmadas bajo un padre tienen DS;
  zonas no firmadas o con `bad=nods` quedan como delegaciones inseguras.

```bash
./target/release/dnssec-labgen generate \
  --denials nsec3:A1B2C3D4:10,nsec,nsec3:B2C3D4E5 \
  --out lab.conf
```

## Malas configuraciones intencionales

Se aplican al TLD llamado `test` (o a cualquier hijo explicito con `bad=`):

| `bad=` | Efecto esperado en el validador |
| --- | --- |
| `expired` | RRSIG vencidas; SERVFAIL/bogus |
| `future` | RRSIG con inicio futuro; SERVFAIL/bogus |
| `alg` | Algoritmo no autorizado (RSASHA1 por defecto); auditoria lo marca |
| `nods` | Zona firmada sin DS; se trata como insegura (`AD=0`) |
| `badds` | DS del padre no coincide con el DNSKEY; SERVFAIL/bogus |
| `tamper` | Registro alterado despues de firmar; SERVFAIL/bogus |

```bash
./target/release/dnssec-labgen generate \
  --bad-configs expired,future,alg,nods,badds,tamper \
  --domains 18 \
  --out lab.conf
```

## Todas las opciones en una sola ejecucion

```bash
# Matriz con todos los algoritmos, NSEC/NSEC3 y las 6 malas configuraciones.
./target/release/dnssec-labgen generate --all-options --out lab.conf --force

# Mismo resultado en JSON, util para scripts.
./target/release/dnssec-labgen generate --all-options --format json --out full.json --force
```

## Presets

```bash
# Arbol simple con los TLD por defecto.
./target/release/dnssec-labgen generate --preset basic --out lab.conf --force

# Reproduce el laboratorio de la Actividad 3 v2 (15 zonas).
./target/release/dnssec-labgen generate --preset activity3 --out lab.conf --force

# Matriz completa.
./target/release/dnssec-labgen generate --preset full --out lab.conf --force
```

## Hijos explicitos

Para control total de un dominio concreto:

```bash
./target/release/dnssec-labgen generate \
  --child 'name=alpha,parent=signed,signed=yes,alg=ED25519,denial=nsec3:DEADBEEF,ds=yes,bad=none,ip=172.40.0.70' \
  --child 'name=roto,parent=signed,signed=yes,alg=ECDSAP256SHA256,denial=nsec,ds=yes,bad=tamper' \
  --out lab.conf
```

Claves admitidas en `--child`: `name`, `parent`, `signed`, `alg`, `denial`,
`ds`, `bad`, `ip`.

## Aplicar al laboratorio BIND

`--apply` escribe `<lab-dir>/lab.conf`, genera los scripts auxiliares
(`dnssec-lab.sh`, `bin/build-tree.sh`, `bin/sign-zones.sh`, `bin/lab-ns.sh` y
`bin/test-tree.sh`) y ejecuta `dnssec-lab.sh build`. Ese build regenera zonas,
`named.conf`, delegaciones, llaves, firmas, DS y trust anchor. No hace falta
tener un laboratorio previo: puede apuntar `--lab-dir` a un directorio vacio.
Requiere las herramientas de BIND (`dnssec-keygen`, `dnssec-signzone`,
`dnssec-verify`, `named`, `dig`).

```bash
# Crear un laboratorio completo desde cero (directorio nuevo).
./target/release/dnssec-labgen generate \
  --domains 20 \
  --lab-dir ~/nuevo-lab \
  --apply

# Reconstruir el laboratorio actual con el preset de la Actividad 3.
./target/release/dnssec-labgen generate \
  --preset activity3 \
  --lab-dir ~/dnssec-lab \
  --apply \
  --force

# Generar 20 dominios y aplicarlos.
./target/release/dnssec-labgen generate \
  --domains 20 \
  --bad-configs expired,future,alg,nods,badds,tamper \
  --lab-dir ~/dnssec-lab \
  --apply \
  --force

# Ver que haria, sin escribir ni ejecutar nada.
./target/release/dnssec-labgen generate --all-options --lab-dir ~/dnssec-lab --apply --dry-run
```

Notas de seguridad:

- Sin `--apply`, solo escribe el manifiesto indicado por `--out`.
- `--force` es obligatorio para sobrescribir un archivo existente, incluido
  `<lab-dir>/lab.conf` cuando se usa `--apply` con otro `--out`.
- Si el laboratorio esta corriendo, el `dnssec-lab.sh build` generado lo
  reinicia para servir las zonas nuevas.
- Para pruebas, use una copia del laboratorio y elimine `.control/` y `.lab.pid`
  antes de ejecutar el build; de lo contrario puede reiniciar el laboratorio
  original.

## Validar y visualizar

```bash
./target/release/dnssec-labgen validate ~/dnssec-lab/lab.conf
./target/release/dnssec-labgen plan ~/dnssec-lab/lab.conf
```

`plan` muestra el arbol, el algoritmo, el modo de negacion, la presencia de DS y
las malas configuraciones.

## Estructura del proyecto

```text
src/main.rs       CLI clap y comandos
src/model.rs      algoritmos, NSEC/NSEC3, DS, malas configuraciones
src/generator.rs  generacion del arbol, IPs, presets y validacion
src/manifest.rs   lectura/escritura de lab.conf, JSON y plan
src/lab.rs        scripts del laboratorio embebidos y su instalacion
```

## Pruebas

```bash
cargo test
```

Las pruebas cubren round-trip del manifiesto, reparto de dominios, unicidad de
IPs, todos los algoritmos/negaciones/malas configuraciones y errores de padres o
IPs duplicadas.
