# Datos

Datos **ficticios** entregados por Interbank para el curso, exportados desde SQL Server (separador `;`).

| Archivo | Qué tiene | Filas |
|---|---|---|
| `fctVision.csv` | Un cliente por fila: segmento, ingreso, saldos, productos, SOW y familia | 16,000 |
| `dimClientes.csv` | Datos del cliente (edad, estado civil, departamento) | 16,000 |
| `dimCanales.csv` | % de meses que usa app, tienda y cajero, y perfil de canal | 16,000 |
| `dimFamilia.csv` | Una familia por fila: ingreso, pasivo, vinculación, puntaje y grupo | 1,500 |
| `dimParametros.csv` | Los supuestos del análisis (umbrales) | 6 |
| `data_familia.csv` | Tabla plana que usa el código de R (sin encabezado) | 1,500 |
| `clusters_familia.csv` | Resultado del k-means por familia | 1,499 |
