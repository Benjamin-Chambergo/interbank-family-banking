# Interbank Family Banking 👨‍👩‍👧

### ¿Qué pasa si el banco deja de ver a sus clientes uno por uno y empieza a verlos como familia?

![SQL Server](https://img.shields.io/badge/SQL%20Server-CC2927?logo=microsoftsqlserver&logoColor=white)
![Power BI](https://img.shields.io/badge/Power%20BI-F2C811?logo=powerbi&logoColor=black)
![R](https://img.shields.io/badge/R-276DC3?logo=r&logoColor=white)

Proyecto final del curso **Sistemas de Información y Análisis de Datos** (Universidad del Pacífico, 2026-II), sobre un caso real que planteó **Interbank**. Lo trabajamos como si fuéramos el equipo de analítica del banco: con sus datos (ficticios), partimos del problema de negocio y terminamos con una propuesta lista para probar.

![Dashboard: resumen](powerbi/capturas/1_resumen.png)

---

## El problema

Interbank gestiona a sus clientes **Renta Alta**, los de mayores ingresos, de forma individual. Pero las decisiones de plata casi siempre se toman en familia: dónde ahorrar, dónde invertir, dónde se abre la cuenta del hijo.

Lo que nos pidieron fue armar esas familias con los datos del banco, ver qué aparece cuando se mira el hogar completo y proponer algo concreto.

## Lo que logramos

- Juntamos **5 bases** (16,000 clientes) y armamos **1,500 familias**. Cada una es un titular con su hijo que tiene cuenta joven, y validamos que ningún vínculo tuviera conflictos.
- Las clasificamos según cuánto valen y qué tan vinculadas están con el banco, en **4 grupos de acción**.
- Encontramos un grupo de **83 familias** que es la oportunidad principal, y de ahí salen las **34** con las que arrancaría un piloto medible.
- Armamos un **dashboard en Power BI** de 6 páginas para seguir el piloto mes a mes.
- Usamos **k-means en R** para comprobar que la priorización tenía sentido.

## Los hallazgos

**1. El banco solo ve la familia de 1 de cada 10 clientes Renta Alta.**
De 3,499 clientes Renta Alta, solo 363 (10.4%) tienen una familia que el banco puede identificar con sus datos. Del resto no sabe quién forma parte del hogar.

**2. Hay familias que ganan igual pero dejan casi 3 veces menos plata en el banco.**
Comparamos familias Renta Alta con muchos productos y con pocos. Las dos ganan cerca de **S/ 11 mil al mes**, pero las poco vinculadas dejan **S/ 3,195** en Interbank y las muy vinculadas **S/ 9,307**. Son **S/ 6,112 menos por familia**.

![Descubrimiento](powerbi/capturas/3_descubrimiento.png)

**3. Casi nadie invierte con el banco.**
El **91.7%** de las familias no tiene ningún producto de inversión ni Cuenta Millonaria, y pasa igual en todos los segmentos.

**4. La mitad de la deuda está en otros bancos.**
En las familias con deuda, solo **~50%** de lo que deben en el sistema financiero está en Interbank. Es lo que se conoce como *share of wallet* (SOW).

**5. Hay una pareja que el banco no ve.**
En **612 familias (40.8%)** el titular es casado o conviviente, pero la pareja no aparece en la base.

**6. El canal ya existe.**
Más de la mitad de los clientes (**54.6%**) es digital, así que la propuesta se puede activar desde la app.

## Cómo priorizamos

| Grupo | Quiénes son | Familias | Qué hacer |
|---|---|---|---|
| **Blindar** | Renta Alta y muy vinculadas | 280 | Cuidarlas |
| **Crecer** | Renta Alta y poco vinculadas | **83** | **La oportunidad principal** |
| **Desarrollar** | Casi Renta Alta (hogar gana ≥ S/ 6,000) | 334 | Acompañarlas |
| **Mantener** | El resto | 803 | Atender por canal digital |

A cada familia le dimos un **puntaje de 0 a 4**. Suma un punto por cada señal de potencial: no invierte, tiene pareja potencial, está poco vinculada o tiene la mayor parte de su deuda en otro banco. El piloto lo forman las **34 familias Crecer con 3 puntos o más**.

![Oportunidad y piloto](powerbi/capturas/4_oportunidad_y_piloto.png)

## La propuesta

**Familia Interbank** funciona en tres pasos:
1. **El banco detecta** a la familia con sus propios datos.
2. **El cliente la confirma** desde la app, con su consentimiento.
3. **El hogar recibe beneficios** según lo que mantiene en el banco entre todos.

![Medición del piloto](powerbi/capturas/5_medicion.png)

Empezamos con las 34 familias y las comparamos con las otras 49 familias Crecer. Si las del piloto mejoran más (pasivo, inversión, productos) y la satisfacción no cae, se amplía por etapas.

> **Escenario:** si las 34 familias llegaran al nivel de pasivo de las más vinculadas, serían **+S/ 249,832** en el banco. Es un escenario optimista para dimensionar, **no una proyección**.

Para armar la propuesta revisamos referentes de banca familiar: ICICI, HDFC y DBS (India), Itaú (Brasil) y Yape (Perú).

## Cómo lo hicimos

```mermaid
flowchart LR
    A[5 bases de Interbank] --> B[SQL Server<br/>limpiar, unir y armar familias]
    B --> C[R<br/>k-means para validar]
    B --> D[Power BI<br/>dashboard]
    C --> D
```

| Herramienta | Para qué la usamos | Archivo |
|---|---|---|
| **SQL Server** | Limpiar las bases, armar el modelo de datos, identificar familias, calcular el puntaje y los grupos | [`sql/Codigo_SQL_Caso2.sql`](sql/Codigo_SQL_Caso2.sql) |
| **R** | Agrupar familias con k-means para comprobar que la priorización se sostiene | [`r/Codigo_R_Caso2.R`](r/Codigo_R_Caso2.R) |
| **Power BI** | Dashboard de 6 páginas con medidas DAX; los supuestos se leen de una tabla, así que se cambian en un solo lugar | [`powerbi/Dashboard_Family_Banking.pbix`](powerbi/Dashboard_Family_Banking.pbix) |

**¿Qué mostró el k-means?** Formó 4 perfiles de familia, y **62 de las 83 familias Crecer** cayeron en el mismo: sin deuda y poco vinculadas. O sea, el grupo que elegimos sí es parecido entre sí.

<details>
<summary>Ejemplo de medidas DAX</summary>

```DAX
% RA con Familia Visible =
DIVIDE (
    CALCULATE ( [Familias Renta Alta], REMOVEFILTERS ( dimFamilia ) ),
    CALCULATE ( [Clientes Renta Alta], REMOVEFILTERS ( dimFamilia ) )
)

Escenario Captacion Piloto =
( [Pasivo Prom BLINDAR (referencia)] - [Pasivo Prom Piloto] ) * [Familias Piloto]
```
</details>

## Lo que no pudimos ver (limitaciones)

- La base de cónyuges no cruzó con la de clientes, así que la pareja es **potencial** (por estado civil). No sumamos sus ingresos.
- Es una sola foto en el tiempo (julio 2026) y no hay datos de rentabilidad ni de satisfacción (NPS). Las metas del piloto son supuestos nuestros.
- Los umbrales (S/ 6,000, 2 productos, 50% de SOW, puntaje 3) los definimos nosotros, porque Interbank no compartió sus criterios internos.
- De las 34 familias del piloto, solo 12 tienen deuda. La compra de deuda aplica solo a ellas.

## Qué hay en el repo

```
├── entregables/   Informe final (PDF), presentación (PDF y PPTX) y anexo analítico
├── sql/           Código SQL completo y comentado
├── r/             Código del k-means
├── powerbi/       Dashboard (.pbix) y capturas
└── data/          Bases que usamos (datos ficticios entregados por Interbank)
```

**Para reproducirlo:** corre el SQL por bloques en SQL Server. Para el k-means, abre R en la carpeta del repo y corre `r/Codigo_R_Caso2.R` (lee `data/data_familia.csv`). El `.pbix` se abre directo en Power BI Desktop.

## Equipo

**Grupo 5:** Benjamin Chambergo Matute · Daniel Córdova Calle · Santiago Salazar Meza
Profesor: Carlos Díaz Rojas · Universidad del Pacífico

---

<sub>Trabajo académico. Los datos son ficticios y fueron entregados por Interbank para el curso; no representan a clientes reales. Esto no es un análisis oficial de Interbank.</sub>
