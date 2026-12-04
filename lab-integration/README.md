# Integracion con el laboratorio BIND

Estos archivos son las versiones ampliadas de los scripts del laboratorio
`~/dnssec-lab` que acompanan al generador Rust. Estan embebidos en el binario:
`dnssec-labgen generate --apply` los instala automaticamente en `--lab-dir`, asi
que no hace falta copiarlos a mano ni tener un laboratorio previo.

Contenido:

- `bin/build-tree.sh`: crea directorios, zonas, delegaciones, `named.conf` y
  las configuraciones de los recursivos a partir de `lab.conf`.
- `bin/sign-zones.sh`: firma zonas y soporta `expired`, `future`, `alg`, `nods`,
  `badds` y `tamper`, ademas de NSEC3 con iteraciones (`nsec3:SALT:ITER`).
- `bin/lab-ns.sh`: levanta todos los servidores del manifiesto en la red aislada.
- `bin/test-tree.sh`: consultas de verificacion generadas desde `lab.conf`.
- `dnssec-lab.sh`: detecta las zonas y ejecuta `build`, por lo que funciona con
  arboles generados dinamicamente.
- `how-to-use.txt`: guia del laboratorio actualizada con el generador.

La copia manual solo es necesaria si se quieren actualizar scripts sin ejecutar
`--apply`:

```bash
cp lab-integration/bin/build-tree.sh ~/dnssec-lab/bin/build-tree.sh
cp lab-integration/bin/sign-zones.sh ~/dnssec-lab/bin/sign-zones.sh
cp lab-integration/bin/lab-ns.sh ~/dnssec-lab/bin/lab-ns.sh
cp lab-integration/bin/test-tree.sh ~/dnssec-lab/bin/test-tree.sh
cp lab-integration/dnssec-lab.sh ~/dnssec-lab/dnssec-lab.sh
chmod +x ~/dnssec-lab/bin/*.sh ~/dnssec-lab/dnssec-lab.sh
```

Despues se puede generar y aplicar un arbol nuevo:

```bash
cd ~/dnssec-labgen
cargo build --release
./target/release/dnssec-labgen generate --preset activity3 \
  --lab-dir ~/dnssec-lab --apply --force
```
