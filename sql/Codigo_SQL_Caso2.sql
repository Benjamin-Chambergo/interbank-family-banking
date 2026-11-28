----------------------------------------------------------------------------------------------------
-- BLOQUE 1: PREPARACION Y CALIDAD DE DATOS
----------------------------------------------------------------------------------------------------
create database Caso_2_Interbank
go
use Caso_2_Interbank
--1. Cambiamos nombres de las tablas
exec sp_rename 'Base_Vision_financiera_clientes', 'fctVision';
exec sp_rename 'Base_Clientes_Dummy', 'srcClientes';
exec sp_rename 'Cuenta_Joven', 'srcCuentaJoven';
exec sp_rename 'Uso_Canales', 'srcCanalesMensual';
exec sp_rename 'SOW_Actualizado', 'srcSOW';

select top 10 * from fctVision
select top 10 * from srcClientes
select top 10 * from srcCuentaJoven
select top 10 * from srcCanalesMensual
select top 10 * from srcSOW

--2. Control para ver si llegaron completas
select 'fctVision' as Tabla, count(*) as Filas from fctVision                -- 16000
union all select 'srcClientes', count(*) from srcClientes                     -- 16000
union all select 'srcCuentaJoven', count(*) from srcCuentaJoven               -- 1500
union all select 'srcCanalesMensual', count(*) from srcCanalesMensual         -- 112000
union all select 'srcSOW', count(*) from srcSOW                               -- 16000

--3. Columnas que no aportan
select distinct FCH_PERIODO, COD_MES from fctVision   -- una sola fila: 2026-07-31 / 202607
select count(Tercer_Nombre) as Con_Dato from srcClientes    -- 0

-- FCH_PERIODO repite lo mismo que COD_MES
alter table fctVision drop column FCH_PERIODO;

-- Tercer_Nombre está 100% vacía en las 16,000 filas
alter table srcClientes drop column Tercer_Nombre;

--4. Calidad: Uso_Canales ya NO trae 1 fila por cliente y mes (hay filas repetidas)
select count(*) as Filas_Totales from srcCanalesMensual   -- 112000
select count(*) as Pares_Cliente_Mes
from (select CODUNICOCLI, CODMES from srcCanalesMensual group by CODUNICOCLI, CODMES) p  -- 70773 (41,227 repetidas)

-- Clientes de Visión que no tienen ninguna fila de canales
select count(*) as Clientes_Sin_Canales
from fctVision
where CODUNICOCLI not in (select CODUNICOCLI from srcCanalesMensual)  -- 8

--5. Calidad: SOW trae filas sin llave (clientes sin deuda)
select count(*) as Filas_Sin_Llave from srcSOW where CODUNICOCLI is null      -- 9733
select count(*) as Sin_Llave_Con_SOW from srcSOW where CODUNICOCLI is null and SOW <> 0   -- 0: todas valen 0

-- Sin llave no se pueden cruzar con nadie: se eliminan. Un SOW ausente significa "sin deuda", no "SOW = 0"
delete from srcSOW where CODUNICOCLI is null
select count(*) as Filas_SOW from srcSOW      -- 6267

--6. Revisamos los tipos de datos
exec sp_columns fctVision
exec sp_columns srcClientes
exec sp_columns srcCuentaJoven
exec sp_columns srcCanalesMensual
exec sp_columns srcSOW

--7. Tipos de dato (deben cuadrar entre las tablas: una llave primaria y su foránea llevan el MISMO tipo)
--   Montos en decimal porque float es aproximado y al sumar acumula errores de centavos

-- fctVision
alter table fctVision alter column CODUNICOCLI bigint
alter table fctVision alter column NRO_DOCUMENTO int
alter table fctVision alter column COD_MES int
alter table fctVision alter column SEGMENTO tinyint
alter table fctVision alter column PRODUCTOS tinyint
alter table fctVision alter column INGRESO_BRUTO int not null
alter table fctVision alter column SALDO_FDP_TOT_PASIVO decimal(12,2) not null
alter table fctVision alter column SALDO_FDP_TOT_ACTIVO decimal(12,2) not null

-- srcClientes
alter table srcClientes alter column CUC_NumCliente bigint
alter table srcClientes alter column Numero_Identificacion int
alter table srcClientes alter column DescFecha_Creacion date
alter table srcClientes alter column Fecha_Actualizacion date
alter table srcClientes alter column Fecha_Nacimiento date null               

-- srcCuentaJoven
alter table srcCuentaJoven alter column COD_MES int
alter table srcCuentaJoven alter column FEC_FORMULARIO date
alter table srcCuentaJoven alter column CODDOC int                         
alter table srcCuentaJoven alter column CODUNICO bigint                      
alter table srcCuentaJoven alter column COD_DOC_MENOR int
alter table srcCuentaJoven alter column COD_CLI_MENOR int
alter table srcCuentaJoven alter column NUM_CUENTA_JOVEN bigint               
alter table srcCuentaJoven alter column COD_SEGMENTO_TITULAR tinyint
alter table srcCuentaJoven alter column EDAD_TITULAR tinyint

-- srcCanalesMensual
alter table srcCanalesMensual alter column CODMES int
alter table srcCanalesMensual alter column CODUNICOCLI bigint
alter table srcCanalesMensual alter column NRO_DOCUMENTO int
alter table srcCanalesMensual alter column COD_TIPO_DOCUMENTO tinyint
alter table srcCanalesMensual alter column FLG_USO_APP_BPI tinyint
alter table srcCanalesMensual alter column FLG_USO_TIENDA tinyint
alter table srcCanalesMensual alter column FLG_USO_CAJERO tinyint

-- srcSOW (CODUNICOCLI y CODDOC ya no tienen nulos)
alter table srcSOW alter column FCH_SBS date
alter table srcSOW alter column CODUNICOCLI bigint
alter table srcSOW alter column CODDOC int
alter table srcSOW alter column SOW decimal(5,3)
go

--8. Se pasa a texto de 6 caracteres y se completa con ceros (60101 -> 060101 = Cajamarca)
alter table srcClientes alter column Ubigeo_Cd int
alter table srcClientes alter column Ubigeo_Cd varchar(6)
go
update srcClientes
set Ubigeo_Cd = right('000000' + Ubigeo_Cd, 6)
go

--9. Verificar el ubigeo
select len(Ubigeo_Cd) as Largo, count(*) as Clientes from srcClientes group by len(Ubigeo_Cd)   -- 6 -> 16000
select count(distinct Ubigeo_Cd) as Ubigeos_Distintos from srcClientes                           -- 28

select * from srcClientes
----------------------------------------------------------------------------------------------------
-- BLOQUE 2: MODELO RELACIONAL (PK, UNIQUE, FK)
-- Las llaves primarias no admiten nulos; las foráneas sí, pero con el mismo tipo que la primaria.
-- Las src apuntan a fctVision por CODUNICOCLI (bigint). El DNI se usa como validación (UNIQUE).
----------------------------------------------------------------------------------------------------
--1. Antes de definir, las claves primarias no pueden ser nulas
alter table fctVision alter column CODUNICOCLI bigint not null
alter table fctVision alter column NRO_DOCUMENTO int not null
alter table srcClientes alter column CUC_NumCliente bigint not null
alter table srcClientes alter column Numero_Identificacion int not null
alter table srcCuentaJoven alter column NUM_CUENTA_JOVEN bigint not null
alter table srcSOW alter column CODUNICOCLI bigint not null
go

--2. Variables primarias
--   fctVision: 1 fila por cliente
alter table fctVision add constraint PK_fctVision_CODUNICOCLI primary key(CODUNICOCLI)
--   DNI único: "un DNI = un cliente". Permite validar los cruces por código con el documento
alter table fctVision add constraint UQ_fctVision_NRO_DOCUMENTO unique(NRO_DOCUMENTO)

alter table srcClientes add constraint PK_srcClientes_CUC_NumCliente primary key(CUC_NumCliente)
alter table srcClientes add constraint UQ_srcClientes_Numero_Identificacion unique(Numero_Identificacion)

--   Cuenta joven: 1 fila por cuenta
alter table srcCuentaJoven add constraint PK_srcCuentaJoven_NUM_CUENTA_JOVEN primary key(NUM_CUENTA_JOVEN)

--   SOW: 1 fila por cliente con deuda
alter table srcSOW add constraint PK_srcSOW_CODUNICOCLI primary key(CODUNICOCLI)

--   Canales NO lleva llave primaria: el par (cliente, mes) se repite (41,227 filas repetidas, Bloque 1)
go

--3. Variables foráneas (pueden ser nulas) del mismo tipo que la primaria a la que apuntan: bigint -> bigint
--   srcClientes.CUC_NumCliente y srcSOW.CODUNICOCLI son a la vez PK y FK (relación 1 a 1 con fctVision)
alter table srcClientes add constraint FK_srcClientes_CUC_NumCliente
	foreign key(CUC_NumCliente) references fctVision(CODUNICOCLI)

alter table srcCuentaJoven add constraint FK_srcCuentaJoven_CODUNICO
	foreign key(CODUNICO) references fctVision(CODUNICOCLI)

alter table srcCanalesMensual add constraint FK_srcCanalesMensual_CODUNICOCLI
	foreign key(CODUNICOCLI) references fctVision(CODUNICOCLI)

alter table srcSOW add constraint FK_srcSOW_CODUNICOCLI
	foreign key(CODUNICOCLI) references fctVision(CODUNICOCLI)



--5. Verificar que el código y el DNI cuentan la misma historia, para ver si coinciden los DNI
select 'srcClientes' as Tabla, count(*) as DNI_Coincide
from srcClientes s inner join fctVision f on s.CUC_NumCliente = f.CODUNICOCLI
where s.Numero_Identificacion = f.NRO_DOCUMENTO                               -- 16000
union all
select 'srcCuentaJoven', count(*)
from srcCuentaJoven s inner join fctVision f on s.CODUNICO = f.CODUNICOCLI
where s.CODDOC = f.NRO_DOCUMENTO                                              -- 1500
union all
select 'srcCanalesMensual', count(*)
from srcCanalesMensual s inner join fctVision f on s.CODUNICOCLI = f.CODUNICOCLI
where s.NRO_DOCUMENTO = f.NRO_DOCUMENTO                                       -- 112000
union all
select 'srcSOW', count(*)
from srcSOW s inner join fctVision f on s.CODUNICOCLI = f.CODUNICOCLI
where s.CODDOC = f.NRO_DOCUMENTO                                              -- 6267


----------------------------------------------------------------------------------------------------
-- BLOQUE 3: DIMENSIONES DE CLIENTE (dimClientes, dimCanales, SOW en fctVision)
----------------------------------------------------------------------------------------------------
--1. Creando tabla
create table dimClientes(CODUNICOCLI bigint not null,
						 Tipo_Persona varchar(15),
						 Genero char(1),
						 Edad tinyint,
						 Estado_Civil varchar(15),
						 Flg_Pareja_Potencial tinyint,
						 Profesion varchar(30),
						 Tipo_Cargo varchar(30),
						 Situacion_Casa varchar(20),
						 Ubigeo char(6),
						 Cod_Depto char(2),
						 Departamento varchar(20))

-- 2. Llenarla desde srcClientes
--   Edad: años cumplidos al 04/11/2026 (fecha que usaInterbank en EDAD_TITULAR). datediff(year) solo cuenta
--   cambios de año calendario, por eso se resta 1 si el cumpleaños de ese año todavía no ha llegado
--   Pareja potencial: casado(a) o conviviente. La pareja NO está identificada en la base
insert into dimClientes(CODUNICOCLI, Tipo_Persona, Genero, Edad, Estado_Civil, Flg_Pareja_Potencial,
						Profesion, Tipo_Cargo, Situacion_Casa, Ubigeo)
select CUC_NumCliente,
	   Tipo_Persona_Desc,
	   Genero_CdGenero,
	   datediff(year, Fecha_Nacimiento, '20261104')
		 - case when dateadd(year, datediff(year, Fecha_Nacimiento, '20261104'), Fecha_Nacimiento) > '20261104'
				then 1 else 0 end,
	   Estado_Civil_Desc,
	   case when Estado_Civil_Desc in ('CASADO(A)', 'CONVIVIENTE') then 1 else 0 end,
	   Profesion_Desc,
	   Tipo_Cargo_Desc,
	   Situacion_Casa_Desc,
	   Ubigeo_Cd
from srcClientes

--3. Departamento a partir del ubigeo (los 2 primeros dígitos son el departamento, supuesto basado en INEI)
update dimClientes
set Cod_Depto = left(Ubigeo, 2)

update dimClientes
set Departamento =
	case Cod_Depto
		when '02' then 'ANCASH'
		when '06' then 'CAJAMARCA'
		when '07' then 'CALLAO'
		when '12' then 'JUNIN'
		when '13' then 'LA LIBERTAD'
		when '14' then 'LAMBAYEQUE'
		when '15' then 'LIMA'
		when '19' then 'PASCO'
		when '20' then 'PIURA'
		when '25' then 'UCAYALI'
		else 'OTRO'
	end
select Cod_Depto, Departamento from dimClientes

--4. Llave primaria y conexión con la tabla de hechos
alter table dimClientes add constraint PK_dimClientes_CODUNICOCLI primary key(CODUNICOCLI)
go
alter table fctVision add constraint FK_fctVision_CODUNICOCLI_dimClientes foreign key(CODUNICOCLI)
	references dimClientes(CODUNICOCLI)

--5. Verificar
select Tipo_Persona, count(*) as Clientes, min(Edad) as Edad_Min, max(Edad) as Edad_Max
from dimClientes
group by Tipo_Persona                

select Estado_Civil, Flg_Pareja_Potencial, count(*) as Clientes
from dimClientes
group by Estado_Civil, Flg_Pareja_Potencial
order by Clientes desc                           -- CASADO 3125 y CONVIVIENTE 2998 con flag 1

select Departamento, count(*) as Clientes from dimClientes group by Departamento order by Clientes desc

-- La edad calculada debe coincidir con EDAD_TITULAR 
select count(*) as Edad_Coincide
from dimClientes d inner join srcCuentaJoven c on d.CODUNICOCLI = c.CODUNICO
where d.Edad = c.EDAD_TITULAR               -- 1500

--6. dimCanales: 1 fila por cliente
create table dimCanales(CODUNICOCLI bigint not null,
						Pct_Meses_App decimal(5,4),
						Pct_Meses_Tienda decimal(5,4),
						Pct_Meses_Cajero decimal(5,4),
						Meses_Observados tinyint,
						Perfil_Canal varchar(15))
--7. Llenarla. Como (cliente, mes) se repite, primero se resume cada par con max(): si en alguna fila del mes
--   usó el canal, ese mes cuenta como "usó" (SUPUESTO). Después el promedio de la marca 0/1 es el % de meses
--   en que usó el canal 
insert into dimCanales(CODUNICOCLI, Pct_Meses_App, Pct_Meses_Tienda, Pct_Meses_Cajero, Meses_Observados)
select CODUNICOCLI,
	   avg(Usa_App * 1.0),
	   avg(Usa_Tienda * 1.0),
	   avg(Usa_Cajero * 1.0),
	   count(*)
from (select CODUNICOCLI, CODMES,
			 max(FLG_USO_APP_BPI) as Usa_App,
			 max(FLG_USO_TIENDA) as Usa_Tienda,
			 max(FLG_USO_CAJERO) as Usa_Cajero
	  from srcCanalesMensual
	  group by CODUNICOCLI, CODMES) m
group by CODUNICOCLI

--   Los 8 clientes sin filas de canales entran con 0 meses observados, porque si no la foránea de fctVision fallaría
insert into dimCanales(CODUNICOCLI, Meses_Observados)
select CODUNICOCLI, 0
from fctVision
where CODUNICOCLI not in (select CODUNICOCLI from dimCanales)

select* from dimCanales

--8. Llave primaria y conexión con la tabla de hechos
alter table dimCanales add constraint PK_dimCanales_CODUNICOCLI primary key(CODUNICOCLI)
alter table fctVision add constraint FK_fctVision_CODUNICOCLI_dimCanales foreign key(CODUNICOCLI)
	references dimCanales(CODUNICOCLI)

--9. Perfil de canal
update dimCanales
set Perfil_Canal =
	case
		when Meses_Observados = 0 then 'SIN DATOS'
		when Pct_Meses_App >= 0.5 and Pct_Meses_Tienda < 0.5 then 'DIGITAL'
		when Pct_Meses_App >= 0.5 and Pct_Meses_Tienda >= 0.5 then 'MIXTO'
		else 'NO DIGITAL'
	end

--10. Verificar
select Perfil_Canal, count(*) as Clientes
from dimCanales
group by Perfil_Canal
order by Clientes desc  -- DIGITAL 8735 / MIXTO 6909 / NO DIGITAL 348 / SIN DATOS 8

--11. SOW dentro de la tabla de hechos (es una medida del cliente, no una dimensión)
--    SOW = null puede ser: sin deuda en el sistema (no es lo mismo que SOW = 0) o
--    deuda sin SOW (6 clientes)
alter table fctVision
add SOW decimal(5,3) null, Flg_Tiene_Deuda tinyint null

update f
set SOW = s.SOW
from fctVision f inner join srcSOW s
on f.CODUNICOCLI = s.CODUNICOCLI

-- La deuda se define por el activo de Visión, no por el SOW (así no depende de que el SOW venga informado)
update fctVision
set Flg_Tiene_Deuda = case when SALDO_FDP_TOT_ACTIVO > 0 then 1 else 0 end

--12. Verificar: los clientes con SOW son exactamente los que tienen activo (deuda) en Visión
select Flg_Tiene_Deuda,
	   count(*) as Clientes,
	   sum(case when SALDO_FDP_TOT_ACTIVO > 0 then 1 else 0 end) as Con_Activo,
	   format(avg(SOW), 'P1') as SOW_Promedio
from fctVision
group by Flg_Tiene_Deuda     -- 1: 6267 / 6267 / ~50%   0: 9733 / 0 / null

----------------------------------------------------------------------------------------------------
-- BLOQUE 4: VINCULOS FAMILIARES Y NIVELES DE CONFIANZA (Familia_ID)
-- Señales de conflicto sobre el vínculo titular-hijo, Nivel_Confianza y Familia_ID.
-- Nota: la pareja solo puede ser POTENCIAL (estado civil), no se puede confirmar con esta base.
----------------------------------------------------------------------------------------------------
--1. Punto de partida: ninguna señal de conflicto
alter table srcCuentaJoven
add Flg_Menor_Repetido tinyint null, Flg_Titular_Repetido tinyint null,
	Flg_Menor_Es_Cliente tinyint null, Flg_Titular_Empresa tinyint null,
	Nivel_Confianza varchar(12) null

update srcCuentaJoven
set Flg_Menor_Repetido = 0, Flg_Titular_Repetido = 0, Flg_Menor_Es_Cliente = 0, Flg_Titular_Empresa = 0

--2. Menor repetido: el mismo menor aparece con varios titulares
update srcCuentaJoven
set Flg_Menor_Repetido = 1
where COD_DOC_MENOR in (select COD_DOC_MENOR from srcCuentaJoven
						group by COD_DOC_MENOR
						having count(*) > 1)

--3. Titular repetido: el mismo titular abre varias cuentas con menores distintos
update srcCuentaJoven
set Flg_Titular_Repetido = 1
where CODUNICO in (select CODUNICO from srcCuentaJoven
				   group by CODUNICO
				   having count(*) > 1)

--4. Menor que ya figura como cliente de Visión (un hijo no debería ser el adulto de otra familia)
update srcCuentaJoven
set Flg_Menor_Es_Cliente = 1
where COD_DOC_MENOR in (select NRO_DOCUMENTO from fctVision)

--5. Titular que es una organización (una empresa no es familia)
update srcCuentaJoven
set Flg_Titular_Empresa = 1
where CODUNICO in (select CUC_NumCliente from srcClientes where Tipo_Persona_Desc = 'ORGANIZATION')

--6. Nivel de confianza del vínculo titular-hijo
update srcCuentaJoven
set Nivel_Confianza =
	case
		when Flg_Menor_Repetido + Flg_Titular_Repetido + Flg_Menor_Es_Cliente + Flg_Titular_Empresa = 0 then 'CONFIRMADA'
		else 'PROBABLE'
	end

--7. Verificar
select Nivel_Confianza, count(*) as Vinculos,
	   sum(Flg_Menor_Repetido) as Menor_Repetido, sum(Flg_Titular_Repetido) as Titular_Repetido,
	   sum(Flg_Menor_Es_Cliente) as Menor_Es_Cliente, sum(Flg_Titular_Empresa) as Titular_Empresa
from srcCuentaJoven
group by Nivel_Confianza   -- CONFIRMADA 1500, sin conflictos

-- Control de calidad (no cambia el nivel): el segmento que Interbank guardó en la cuenta joven vs el de Visión
select count(*) as Segmento_Distinto
from srcCuentaJoven c inner join fctVision f on c.CODUNICO = f.CODUNICOCLI
where c.COD_SEGMENTO_TITULAR <> f.SEGMENTO  -- 869 de 1500: se usa el de fctVision

-- Cuentas jóvenes abiertas después del corte de Visión (202607)
select count(*) as Abiertas_Despues_Del_Corte from srcCuentaJoven where COD_MES > 202607 -- 115

--8. Columnas nuevas en fctVision: a qué familia pertenece cada cliente y cuántos hijos tiene
alter table fctVision
add Familia_ID int null, Nro_Hijos_CJ tinyint null

update fctVision set Nro_Hijos_CJ = 0

--9. Familia_ID = DNI del titular. Solo entran vínculos CONFIRMADOS
update f
set Familia_ID = f.NRO_DOCUMENTO, Nro_Hijos_CJ = 1
from fctVision f inner join srcCuentaJoven c
on f.CODUNICOCLI = c.CODUNICO
where c.Nivel_Confianza = 'CONFIRMADA'
go

--10. Verificar
select count(Familia_ID) as Adultos_Con_Familia,
	   count(distinct Familia_ID) as Familias
from fctVision       

--11. Control: hoy cada familia debe tener exactamente 1 adulto observado
select Familia_ID, count(*) as Adultos
from fctVision
where Familia_ID is not null
group by Familia_ID
having count(*) > 1    -- 0 filas entonces todos tienen exactamente 1


----------------------------------------------------------------------------------------------------
-- BLOQUE 5: VISION FAMILIAR (dimParametros y dimFamilia)
-- Umbrales en una tabla (dato vs supuesto), dimFamilia (1 fila por familia) y su clasificación.
----------------------------------------------------------------------------------------------------
--1. Ahora comenzamos con los parámetros
create table dimParametros(
	Parametro varchar(30) not null,
	Valor decimal(12,2) not null,
	Tipo varchar(10) not null,           -- DATO (viene de Interbank) o SUPUESTO (nuestro)
	Descripcion varchar(150) not null,
	constraint PK_dimParametros_Parametro primary key(Parametro)
)

insert into dimParametros(Parametro, Valor, Tipo, Descripcion) values
('UMBRAL_INGRESO_ALTO', 15000,  'SUPUESTO', 'Ingreso del hogar desde el cual es Premium (Interbank no informo montos; referencia del enunciado)'),
('UMBRAL_PASIVO_ALTO',  100000, 'SUPUESTO', 'Pasivos del hogar desde los cuales es Premium (Interbank no informo montos; referencia del enunciado)'),
('UMBRAL_INGRESO_PRE',  6000,   'SUPUESTO', 'Ingreso del hogar desde el cual un hogar fuera de Renta Alta es Pre-Renta Alta (piso del Segmento 4: 6001)')

select * from dimParametros

--2. Crear la dimensión (1 fila por familia)
create table dimFamilia(Familia_ID int not null,
						Nro_Adultos tinyint,
						Nro_Hijos tinyint,
						Edad_Max tinyint,
						Ingreso_Hogar int,
						Pasivo_Hogar decimal(12,2),
						Activo_Hogar decimal(12,2),
						Productos_Hogar int,
						Nro_Miembros_Seg4 tinyint,
						Hogar_Tiene_Inversion tinyint,
						Hogar_Tiene_Cta_Millonaria tinyint,
						Flg_Pareja_Potencial tinyint,
						Hogar_Tiene_Deuda tinyint,
						SOW_Promedio decimal(5,3))
go

--3. Llenarla agrupando a los clientes por familia
--   (si algún día llega la tabla de cónyuges, esta consulta no cambia: solo se amplía el Familia_ID)
insert into dimFamilia(Familia_ID, Nro_Adultos, Nro_Hijos, Edad_Max, Ingreso_Hogar, Pasivo_Hogar, Activo_Hogar,
					   Productos_Hogar, Nro_Miembros_Seg4, Hogar_Tiene_Inversion, Hogar_Tiene_Cta_Millonaria,
					   Flg_Pareja_Potencial, Hogar_Tiene_Deuda, SOW_Promedio)
select f.Familia_ID,
	   count(*),
	   sum(f.Nro_Hijos_CJ),
	   max(d.Edad),
	   sum(f.INGRESO_BRUTO),
	   sum(f.SALDO_FDP_TOT_PASIVO),
	   sum(f.SALDO_FDP_TOT_ACTIVO),
	   sum(f.PRODUCTOS),
	   sum(case when f.SEGMENTO = 4 then 1 else 0 end),         -- Segmento 4 = Renta Alta (DATO de Interbank)
	   max(case when f.FLG_CLIENTE_INVERSION = 'S' then 1 else 0 end),
	   max(case when f.FLG_CLIENTE_MILLONARIA = 'S' then 1 else 0 end),
	   max(d.Flg_Pareja_Potencial),
	   max(f.Flg_Tiene_Deuda),
	   avg(f.SOW)
from fctVision f inner join dimClientes d
on f.CODUNICOCLI = d.CODUNICOCLI
where f.Familia_ID is not null
group by f.Familia_ID

--4. Llave primaria y conexión con la tabla de hechos
alter table dimFamilia add constraint PK_dimFamilia_Familia_ID primary key(Familia_ID)
alter table fctVision add constraint FK_fctVision_Familia_ID foreign key(Familia_ID)
	references dimFamilia(Familia_ID)

--5. Columnas de clasificación (los umbrales salen de dimParametros)
alter table dimFamilia
add Tipo_Familia varchar(40), Flg_Renta_Alta tinyint, Flg_Premium tinyint,
	Segmento_Familiar varchar(30), Flg_Brecha_Inversion tinyint

update dimFamilia
set Tipo_Familia =
	case
		when Flg_Pareja_Potencial = 1 then 'TITULAR CON HIJO Y PAREJA POTENCIAL'
		else 'TITULAR CON HIJO'
	end

-- Renta Alta: algún miembro del hogar está en el Segmento 4
update dimFamilia
set Flg_Renta_Alta = case when Nro_Miembros_Seg4 > 0 then 1 else 0 end

-- Premium: Renta Alta que además supera los montos de referencia
update dimFamilia
set Flg_Premium =
	case
		when Flg_Renta_Alta = 1
		 and (Ingreso_Hogar > (select Valor from dimParametros where Parametro = 'UMBRAL_INGRESO_ALTO')
		   or Pasivo_Hogar  > (select Valor from dimParametros where Parametro = 'UMBRAL_PASIVO_ALTO')) then 1
		else 0
	end

update dimFamilia
set Segmento_Familiar =
	case
		when Flg_Renta_Alta = 1 then '1. RENTA ALTA FAMILIAR'
		when Ingreso_Hogar >= (select Valor from dimParametros where Parametro = 'UMBRAL_INGRESO_PRE') then '2. PRE-RENTA ALTA FAMILIAR'
		else '3. FAMILIA MASIVA'
	end

-- Brecha: el hogar no tiene ningún producto de inversión ni Cuenta Millonaria
update dimFamilia
set Flg_Brecha_Inversion =
	case
		when Hogar_Tiene_Inversion = 0 and Hogar_Tiene_Cta_Millonaria = 0 then 1
		else 0
	end

--6. Verificar
select count(*) as Familias, sum(Nro_Hijos) as Hijos_Total,
	   sum(Flg_Renta_Alta) as Hogares_RA, sum(Flg_Premium) as Hogares_Premium,
	   sum(Flg_Brecha_Inversion) as Con_Brecha, sum(Flg_Pareja_Potencial) as Con_Pareja_Potencial
from dimFamilia                                                               -- 1500 / 1500 / 363 / 45 / 1375 / 612

select Tipo_Familia, count(*) as Familias from dimFamilia group by Tipo_Familia
select Segmento_Familiar, count(*) as Familias from dimFamilia group by Segmento_Familiar order by Segmento_Familiar   -- 363 / 334 / 803

----------------------------------------------------------------------------------------------------
-- BLOQUE 6: INSIGHTS (hallazgos para la presentación)
-- 6.1 tamaño del problema, 6.2 pareja potencial, 6.3 brecha de inversión, 6.4 deuda y share of wallet.
----------------------------------------------------------------------------------------------------
--6.1 Cuántos clientes Renta Alta tienen una familia visible
select
	(select count(*) from fctVision) as Clientes_Total,
	(select count(*) from fctVision where SEGMENTO = 4) as Clientes_Renta_Alta,
	(select count(*) from fctVision where SEGMENTO = 4 and Familia_ID is not null) as RA_Con_Familia,
	(select count(*) from fctVision
	 where SEGMENTO <> 4
	   and INGRESO_BRUTO >= (select Valor from dimParametros where Parametro = 'UMBRAL_INGRESO_PRE')) as Pre_RA_Individual
-- 16000 / 3499 / 363 / 3543

select format(sum(case when Familia_ID is not null then 1 else 0 end) * 1.0 / count(*), 'P1') as Pct_RA_Con_Familia
from fctVision
where SEGMENTO = 4                                                            -- 10.4%

--6.2 Pareja potencial por segmento familiar (la pareja no es cliente o no está identificada)
select Segmento_Familiar,
	   count(*) as Familias,
	   sum(Flg_Pareja_Potencial) as Con_Pareja_Potencial,
	   format(sum(Flg_Pareja_Potencial) * 1.0 / count(*), 'P1') as Pct_Pareja_Potencial
from dimFamilia
group by Segmento_Familiar
order by Segmento_Familiar

--6.3 Brecha de inversión por segmento
select Segmento_Familiar,
	   count(*) as Familias,
	   sum(Flg_Brecha_Inversion) as Sin_Inversion,
	   format(sum(Flg_Brecha_Inversion) * 1.0 / count(*), 'P1') as Pct_Sin_Inversion
from dimFamilia
group by Segmento_Familiar
order by Segmento_Familiar

--6.4 Deuda y share of wallet por segmento (el SOW solo existe para quienes tienen deuda)
select Segmento_Familiar,
	   count(*) as Familias,
	   sum(Hogar_Tiene_Deuda) as Con_Deuda,
	   format(avg(SOW_Promedio), 'P1') as SOW_Promedio
from dimFamilia
group by Segmento_Familiar
order by Segmento_Familiar


----------------------------------------------------------------------------------------------------
-- BLOQUE 7: PRIORIZACION Y PILOTO
-- Vinculación, SOW bajo, puntaje de potencial, cuadrantes, matriz valor x vinculación y lista del piloto.
----------------------------------------------------------------------------------------------------
--1. Parámetros nuevos
insert into dimParametros(Parametro, Valor, Tipo, Descripcion) values
('UMBRAL_PRODUCTOS', 2,   'SUPUESTO', 'Productos promedio por adulto para considerar vinculacion Alta'),
('UMBRAL_SOW',       0.5, 'SUPUESTO', 'SOW menor a este valor: la deuda del cliente esta repartida en otras entidades'),
('SCORE_MIN_PILOTO', 3,   'SUPUESTO', 'Puntaje de potencial minimo para entrar al piloto')

--2. Columnas nuevas en dimFamilia
alter table dimFamilia
add Productos_Por_Adulto decimal(4,2), Vinculacion varchar(10), Flg_SOW_Bajo tinyint,
	Score_Potencial tinyint, Cuadrante varchar(15)

--3. Vinculación: productos promedio por adulto del hogar
update dimFamilia
set Productos_Por_Adulto = Productos_Hogar * 1.0 / Nro_Adultos

update dimFamilia
set Vinculacion =
	case
		when Productos_Por_Adulto >= (select Valor from dimParametros where Parametro = 'UMBRAL_PRODUCTOS') then 'ALTA'
		else 'BAJA'
	end

--4. SOW bajo: tiene deuda y menos de la mitad está en Interbank (si no tiene deuda, SOW_Promedio es null y queda en 0)
update dimFamilia
set Flg_SOW_Bajo =
	case
		when SOW_Promedio < (select Valor from dimParametros where Parametro = 'UMBRAL_SOW') then 1
		else 0
	end

--5. Puntaje de potencial: una señal por brecha de inversión, pareja potencial, vinculación baja y SOW bajo
update dimFamilia
set Score_Potencial = Flg_Brecha_Inversion + Flg_Pareja_Potencial + Flg_SOW_Bajo
					  + (case when Vinculacion = 'BAJA' then 1 else 0 end)
--6. Cuadrante
update dimFamilia
set Cuadrante =
	case
		when Flg_Renta_Alta = 1 and Vinculacion = 'ALTA' then 'BLINDAR'
		when Flg_Renta_Alta = 1 then 'CRECER'
		when Segmento_Familiar like '2%' then 'DESARROLLAR'
		else 'MANTENER'
	end

--7. Verificar: cuántas familias hay en cada cuadrante
select Cuadrante, count(*) as Familias
from dimFamilia
group by Cuadrante
order by Familias desc    -- MANTENER 803, DESARROLLAR 334, BLINDAR 280, CRECER 83

--8. Matriz de priorización (valor x vinculación) con tamaño y perfil de cada celda
select Segmento_Familiar, Vinculacion, count(*) as Familias,
	   round(avg(Ingreso_Hogar), 0) as Ingreso_Medio, round(avg(Pasivo_Hogar), 0) as Pasivo_Medio
from dimFamilia
group by Segmento_Familiar, Vinculacion
order by Segmento_Familiar, Vinculacion

--9. Distribución del puntaje en los hogares CRECER
select Score_Potencial, count(*) as Familias
from dimFamilia
where Cuadrante = 'CRECER'
group by Score_Potencial
order by Score_Potencial  -- 1: 3 / 2: 46 / 3: 33 / 4: 1

--10. Lista del piloto: hogares CRECER con el puntaje mínimo, de mayor a menor pasivo
select Familia_ID, Tipo_Familia, Ingreso_Hogar, Pasivo_Hogar, Productos_Por_Adulto, SOW_Promedio, Score_Potencial
from dimFamilia
where Cuadrante = 'CRECER'
  and Score_Potencial >= (select Valor from dimParametros where Parametro = 'SCORE_MIN_PILOTO')
order by Pasivo_Hogar desc     -- 34 familias

----------------------------------------------------------------------------------------------------
-- BLOQUE 8: Salida para R y Power BI
-- Uso de la app por hogar y tabla plana (1 fila por familia) para exportarlo a R y clusterizarlo
----------------------------------------------------------------------------------------------------
--1. Uso de la app por hogar: promedio de sus miembros
alter table dimFamilia
add Uso_App_Hogar decimal(5,4)

update dimFamilia
set Uso_App_Hogar = (select avg(c.Pct_Meses_App)
					 from fctVision f inner join dimCanales c
					 on f.CODUNICOCLI = c.CODUNICOCLI
					 where f.Familia_ID = dimFamilia.Familia_ID)

--2. Verificar: promedio general y de los hogares Renta Alta
select format(avg(Uso_App_Hogar), 'P1') as Uso_App_Total,
	   format(avg(case when Flg_Renta_Alta = 1 then Uso_App_Hogar end), 'P1') as Uso_App_RA
from dimFamilia

--3. Tabla plana para R (1 fila por familia)
select Familia_ID, Tipo_Familia, Nro_Hijos, Edad_Max, Ingreso_Hogar, Pasivo_Hogar, Activo_Hogar,
	   Productos_Por_Adulto, Uso_App_Hogar, Hogar_Tiene_Deuda, SOW_Promedio, Segmento_Familiar, Cuadrante
from dimFamilia

--EXPORTACION DE DATA PARA POWER BI
select * from fctVision    
select * from dimClientes      
select * from dimFamilia     
select * from dimCanales      
select * from dimParametros