# Cheatsheet - dnssec-labgen

Referencia rapida de los comandos del generador y del laboratorio generado.
Para definiciones de conceptos, archivos y partes internas, ver
[DICCIONARIO.md](DICCIONARIO.md).

## 1. Compilar e instalar

```bash
cd ~/dnssec-labgen
cargo build --release
./target/release/dnssec-labgen --help

# Instalar el binario en ~/.cargo/bin
cargo install --path . --force
```

Si ya esta instalado:

```bash
dnssec-labgen --version
dnssec-labgen options
```

## 2. Comandos principales

```bash
dnssec-labgen generate    # genera lab.conf o JSON
dnssec-labgen options     # lista algoritmos, negaciones, malas configuraciones y presets
dnssec-labgen validate    # valida un lab.conf existente
dnssec-labgen plan        # dibuja el arbol y la cadena de confianza
```

```bash
dnssec-labgen validate ~/dnssec-lab/lab.conf
dnssec-labgen plan ~/dnssec-lab/lab.conf
```

## 3. Creacion individual

### Un solo algoritmo

```bash
dnssec-labgen generate --algorithm ED25519 --out lab.conf --force
```

Algoritmos disponibles:

```text
ECDSAP256SHA256  ECDSAP384SHA384  ED25519  ED448
RSASHA256        RSASHA512        RSASHA1
```

Tambien se acepta el numero de algoritmo: `13`, `14`, `15`, `16`, `8`, `10`, `5`.

### Una sola negacion de existencia

```bash
dnssec-labgen generate --denial nsec --out lab.conf --force
dnssec-labgen generate --denial nsec3:A1B2C3D4 --out lab.conf --force
dnssec-labgen generate --denial nsec3:A1B2C3D4:10 --out lab.conf --force
```

`--denial none` no se puede usar para todo el arbol porque la raiz y los TLD
por defecto son firmados. Para una zona insegura individual, usar un hijo
explicito:

```bash
dnssec-labgen generate \
  --child 'name=insegura,parent=unsigned,signed=no,denial=none,ds=no' \
  --out lab.conf --force
```

### Una sola mala configuracion

```bash
dnssec-labgen generate --bad-configs expired --out lab.conf --force
dnssec-labgen generate --bad-configs future  --out lab.conf --force
dnssec-labgen generate --bad-configs alg     --out lab.conf --force
dnssec-labgen generate --bad-configs nods    --out lab.conf --force
dnssec-labgen generate --bad-configs badds   --out lab.conf --force
dnssec-labgen generate --bad-configs tamper  --out lab.conf --force
```

Las malas configuraciones se aplican a los hijos del TLD `test`. Para aplicarlas
a otro dominio, usar un hijo explicito con `bad=`.

### Un hijo explicito

```bash
dnssec-labgen generate \
  --child 'name=alpha,parent=signed,signed=yes,alg=ED25519,denial=nsec3:DEADBEEF,ds=yes,bad=none,ip=172.40.0.70' \
  --out lab.conf --force
```

Claves de `--child`:

```text
name  parent  signed  alg  denial  ds  bad  ip
```

`--child` se puede repetir:

```bash
dnssec-labgen generate \
  --child 'name=alpha,parent=signed,alg=ED25519,denial=nsec' \
  --child 'name=roto,parent=signed,bad=tamper' \
  --out lab.conf --force
```

### Cantidad de dominios

```bash
# Total de hijos repartidos entre los TLD
dnssec-labgen generate --domains 20 --out lab.conf --force

# Cantidad fija por TLD
dnssec-labgen generate --children-per-tld 5 --out lab.conf --force

# Hijos firmados dentro de cada TLD firmado
dnssec-labgen generate --signed-children 3 --out lab.conf --force
```

### TLD personalizados

```bash
dnssec-labgen generate \
  --signed-tlds signed,test \
  --unsigned-tlds unsigned \
  --out lab.conf --force
```

## 4. Creacion en conjunto

### Rotar varios algoritmos

```bash
dnssec-labgen generate \
  --algorithms ECDSAP256SHA256,ECDSAP384SHA384,ED25519,ED448,RSASHA256,RSASHA512 \
  --out lab.conf --force
```

### Rotar varias negaciones

```bash
dnssec-labgen generate \
  --denials nsec3:A1B2C3D4:10,nsec,nsec3:B2C3D4E5 \
  --out lab.conf --force
```

### Aplicar todas las malas configuraciones

```bash
dnssec-labgen generate \
  --bad-configs expired,future,alg,nods,badds,tamper \
  --out lab.conf --force
```

### Matriz completa

```bash
# Todos los algoritmos, NSEC/NSEC3 y las 6 malas configuraciones
dnssec-labgen generate --all-options --out lab.conf --force

# La misma matriz en JSON
dnssec-labgen generate --all-options --format json --out full.json --force

# Equivalente a --all-options
dnssec-labgen generate --preset full --out lab.conf --force
```

### Todo combinado con opciones propias

```bash
dnssec-labgen generate \
  --domains 24 \
  --signed-tlds signed,test \
  --unsigned-tlds unsigned \
  --algorithms all \
  --denials all \
  --bad-configs expired,future,alg,nods,badds,tamper \
  --ip-prefix 172.40.0 \
  --ip-start 10 \
  --name-prefix lab \
  --out lab.conf --force
```

## 5. Presets

```bash
# Arbol simple con los TLD por defecto
dnssec-labgen generate --preset basic --out lab.conf --force

# Laboratorio de la Actividad 3 v2 (15 zonas)
dnssec-labgen generate --preset activity3 --out lab.conf --force

# Matriz completa (28 zonas)
dnssec-labgen generate --preset full --out lab.conf --force
```

## 6. Opciones de salida

```bash
# Escribir lab.conf
dnssec-labgen generate --out lab.conf --force

# Escribir a stdout
dnssec-labgen generate --out - --force

# JSON estructurado
dnssec-labgen generate --format json --out full.json --force

# Sobrescribir un archivo existente
dnssec-labgen generate --out lab.conf --force
```

## 7. Crear el laboratorio completo desde cero

`--apply` genera el manifiesto, instala todos los scripts necesarios y construye
zonas, delegaciones, `named.conf`, llaves, firmas, DS y trust anchor.

```bash
# Directorio nuevo: no hace falta --force
dnssec-labgen generate \
  --domains 20 \
  --bad-configs expired,future,alg,nods,badds,tamper \
  --lab-dir ~/nuevo-lab \
  --apply

# Laboratorio existente: hace falta --force para reemplazar lab.conf
dnssec-labgen generate --preset activity3 --lab-dir ~/dnssec-lab --apply --force

# Matriz completa aplicada
dnssec-labgen generate --all-options --lab-dir ~/dnssec-lab --apply --force
```

Scripts generados automaticamente en `--lab-dir`:

```text
dnssec-lab.sh
bin/build-tree.sh
bin/sign-zones.sh
bin/lab-ns.sh
bin/test-tree.sh
```

Requisitos para `--apply`:

```text
named  dig  dnssec-keygen  dnssec-signzone  dnssec-verify
```

## 8. Simular sin escribir nada

```bash
dnssec-labgen generate \
  --all-options \
  --lab-dir ~/dnssec-lab \
  --apply \
  --dry-run
```

`--dry-run` muestra el manifiesto y los scripts que generaria, pero no escribe
archivos ni ejecuta el build.

## 9. Comandos del laboratorio generado

```bash
cd ~/dnssec-lab

./dnssec-lab.sh sign           # genera llaves, firma y crea el trust anchor
./dnssec-lab.sh start          # firma si hace falta, levanta y ejecuta test
./dnssec-lab.sh stop           # detiene el laboratorio
./dnssec-lab.sh status         # estado de los procesos
./dnssec-lab.sh test           # consultas de verificacion DNSSEC
./dnssec-lab.sh tamper         # altera una zona firmada sin re-firmar
./dnssec-lab.sh build          # regenera zonas desde lab.conf y vuelve a firmar
./dnssec-lab.sh logs           # logs de todos los servidores
./dnssec-lab.sh logs root      # logs de un servidor concreto
```

Consultas:

```bash
./dnssec-lab.sh dig www.signed A
./dnssec-lab.sh digsec www.alpha.signed A +dnssec
./dnssec-lab.sh digplain www.alpha.signed A +dnssec
./dnssec-lab.sh exec 'ps -o pid,comm,args -C named'
```

Reconstruir solo con el manifiesto actual:

```bash
~/dnssec-lab/dnssec-lab.sh build
```

## 10. Flujo recomendado

### Crear un laboratorio nuevo

```bash
cd ~/dnssec-labgen
cargo build --release

./target/release/dnssec-labgen generate \
  --domains 20 \
  --bad-configs expired,future,alg,nods,badds,tamper \
  --lab-dir ~/nuevo-lab \
  --apply

~/nuevo-lab/dnssec-lab.sh start
~/nuevo-lab/dnssec-lab.sh test
~/nuevo-lab/dnssec-lab.sh stop
```

### Cambiar un laboratorio existente

```bash
./target/release/dnssec-labgen generate \
  --preset activity3 \
  --lab-dir ~/dnssec-lab \
  --apply \
  --force

~/dnssec-lab/dnssec-lab.sh start
```

### Revisar antes de aplicar

```bash
./target/release/dnssec-labgen generate \
  --all-options \
  --lab-dir ~/dnssec-lab \
  --apply \
  --dry-run
```

## 11. Errores comunes

```text
el archivo ... ya existe
```

Agregar `--force`.

```text
--apply requiere --lab-dir
```

Indicar el directorio:

```bash
--lab-dir ~/dnssec-lab
```

```text
--apply requiere --format manifest
```

`--apply` solo funciona con `--format manifest`; no usar `--format json` junto
con `--apply`.

```text
IP reservada para el laboratorio: 172.40.0.100
```

Las IPs `.100` y `.101` estan reservadas para los recursivos. Usar otro valor.

```text
la zona ... usa RSASHA1 con NSEC3
```

RSASHA1 solo admite NSEC. El generador lo corrige automaticamente al crear
zonas; si aparece al validar un manifiesto manual, cambiar `nsec3:...` por
`nsec`.

```text
se agotaron las direcciones IPv4 del prefijo
```

El laboratorio usa un `/24`, asi que la cantidad de IPs utiles es limitada.
Reducir `--domains` o `--children-per-tld`, o bajar `--ip-start` para aprovechar
mas direcciones.

## 12. Ayuda

```bash
dnssec-labgen --help
dnssec-labgen generate --help
dnssec-labgen options
```
