library(ggplot2)
library(tidyverse)
library(cluster)
library(factoextra)
library(NbClust)
library(gridExtra)


datos = read.csv("data/data_familia.csv",
                 header = FALSE, sep = ";", na.strings = c("NULL", "NA", ""))
names(datos) = c("Familia_ID","Tipo_Familia","Nro_Hijos","Edad_Max","Ingreso_Hogar","Pasivo_Hogar",
                 "Activo_Hogar","Productos_Por_Adulto","Uso_App_Hogar","Hogar_Tiene_Deuda",
                 "SOW_Promedio","Segmento_Familiar","Cuadrante")
str(datos)
colSums(is.na(datos))

# 2. Quitar la familia sin dato de app
datos = datos[!is.na(datos$Uso_App_Hogar), ]
nrow(datos)      # 1499

# 3. Variables numéricas y estandarizar
vars_num = c("Edad_Max","Ingreso_Hogar","Pasivo_Hogar","Activo_Hogar",
             "Productos_Por_Adulto","Uso_App_Hogar","Hogar_Tiene_Deuda")
num_vars = datos[vars_num]
head(num_vars)
num_scaled = scale(num_vars)

# 4. Número óptimo de clusters
set.seed(123)
psilhouette = fviz_nbclust(num_scaled, kmeans, method = "silhouette")
pelbow = fviz_nbclust(num_scaled, kmeans, method = "wss", k.max = 15,
                      diss = get_dist(num_scaled, method = "euclidean"), nstart = 15)
pgapstat = fviz_nbclust(num_scaled, kmeans, method = "gap_stat")  

grid.arrange(psilhouette, pelbow, pgapstat, nrow = 2)


# Comprobación: ¿k = 2 es solo con deuda vs sin deuda?
set.seed(123)
km2 = kmeans(num_scaled, centers = 2, nstart = 25)
table(km2$cluster, datos$Hogar_Tiene_Deuda)

# k-means final con k = 4
k = 4
set.seed(123)
km = kmeans(num_scaled, centers = k, nstart = 25, iter.max = 50)
datos$cluster_km = factor(km$cluster)

table(datos$cluster_km)             # tamaño de cada grupo
(km$size / nrow(datos)) * 100       # % de familias en cada grupo
(km$betweenss / km$totss) * 100  


# Perfil de cada cluster
aggregate(cbind(Edad_Max, Ingreso_Hogar, Pasivo_Hogar, Activo_Hogar, Productos_Por_Adulto, Uso_App_Hogar) ~ cluster_km,
          data = datos, FUN = median)
aggregate(Hogar_Tiene_Deuda ~ cluster_km, data = datos, FUN = mean)

# Cruce con lo construido en SQL
table(datos$cluster_km, datos$Segmento_Familiar)
table(datos$cluster_km, datos$Cuadrante)

# ANOVA
summary(aov(Ingreso_Hogar ~ cluster_km, data = datos))
summary(aov(Pasivo_Hogar ~ cluster_km, data = datos))
summary(aov(Activo_Hogar ~ cluster_km, data = datos))

write.csv(datos[, c("Familia_ID", "cluster_km")], "data/clusters_familia.csv", row.names = FALSE)

