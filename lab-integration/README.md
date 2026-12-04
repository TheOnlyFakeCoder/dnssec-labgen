# Integracion con el laboratorio BIND

Estos archivos son las versiones ampliadas de los scripts del laboratorio
`~/dnssec-lab` que acompanan al generador Rust:

- `bin/sign-zones.sh`: firma zonas y soporta `expired`, `future`, `alg`, `nods`,
  `badds` y `tamper`, ademas de NSEC3 con iteraciones (`nsec3:SALT:ITER`).
- `dnssec-lab.sh`: detecta las zonas firmadas leyendo `lab.conf`, por lo que
  funciona con arboles generados dinamicamente.
- `how-to-use.txt`: guia del laboratorio actualizada con el generador.

Para integrarlos en un laboratorio existente:

```bash
cp lab-integration/bin/sign-zones.sh ~/dnssec-lab/bin/sign-zones.sh
cp lab-integration/dnssec-lab.sh ~/dnssec-lab/dnssec-lab.sh
chmod +x ~/dnssec-lab/bin/sign-zones.sh ~/dnssec-lab/dnssec-lab.sh
```

Despues se puede generar y aplicar un arbol nuevo:

```bash
cd ~/dnssec-labgen
cargo build --release
./target/release/dnssec-labgen generate --preset activity3 \
  --lab-dir ~/dnssec-lab --apply --force
```
