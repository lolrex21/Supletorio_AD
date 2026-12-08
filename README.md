# DistriStore - Supletorio Aplicaciones Distribuidas

Sistema distribuido de pedidos compuesto por:

| Componente | Carpeta | Puerto |
|---|---|---|
| API Pedidos (2 instancias) | `api_pedidos/` | 5001, 5002 |
| API Inventario | `api_inventario/` | 5003 |
| Facturación SOAP | `facturacion_soap/` | 5004 |
| API Logística | `api_logistica/` | 5005 |
| Kafka + consumidor (MongoDB) | `kafka/` | 9092 |
| Balanceador NGINX | `nginx/` | 80 |
| Alta disponibilidad Keepalived | `keepalived/` | IP virtual |
| Base de datos PostgreSQL (Supabase) | `base_datos/` | - |
| MongoDB (Atlas) | - | - |
| App Flutter | `app_flutter/` | - |

## Requisitos

- Python 3.10+
- Cuenta en Supabase (PostgreSQL)
- Cuenta en MongoDB Atlas
- Docker (para Kafka)
- NGINX y Keepalived (en las VMs del balanceador)
- Flutter SDK

## Configuración de IPs

Estos son los archivos donde se deben cambiar las IPs según la red donde se despliegue.

### 1. Variables de entorno (`.env`)

Cada servicio lee su configuración de un archivo `.env`. Copiar el `.env.example` y completarlo:

```bash
cp api_pedidos/.env.example api_pedidos/.env
cp api_inventario/.env.example api_inventario/.env
cp api_logistica/.env.example api_logistica/.env
cp facturacion_soap/.env.example facturacion_soap/.env
cp kafka/consumidor/.env.example kafka/consumidor/.env
```

| Variable | Archivos | Qué poner |
|---|---|---|
| `DATABASE_URL` | `api_pedidos`, `api_inventario`, `api_logistica`, `facturacion_soap` Cadena de conexión de Supabase (Project Settings > Database > Connection string) |
| `JWT_SECRET` | `api_pedidos`, `api_inventario`, `api_logistica` | El mismo secreto en los tres servicios |
| `URL_LOGISTICA` | `api_pedidos` | `http://IP_LOGISTICA:5005` |
| `URL_FACTURACION` | `api_pedidos` | `http://IP_FACTURACION:5004` |
| `KAFKA_SERVIDOR` | `api_pedidos`, `kafka/consumidor` | `IP_KAFKA:9092` |
| `MONGO_URI` | `api_pedidos`, `kafka/consumidor` Cadena de conexión de Atlas (`mongodb+srv://usuario:clave@cluster.mongodb.net/`) |

### 2. NGINX - `nginx/distristore.conf`

En los bloques `upstream`, reemplazar `10.79.9.27` por la IP de la máquina donde corren las APIs:

```nginx
upstream pedidos {
    server IP_APIS:5001 max_fails=1 fail_timeout=10s;
    server IP_APIS:5002 max_fails=1 fail_timeout=10s;
}
```

Lo mismo para `inventario` (5003), `facturacion` (5004) y `logistica` (5005).

### 3. Keepalived - `keepalived/keepalived_vm1.conf` y `keepalived_vm2.conf`

| Campo | VM1 | VM2 |
|---|---|---|
| `unicast_src_ip` | IP de la VM1 (`10.79.9.66`) | IP de la VM2 (`10.79.9.65`) |
| `unicast_peer` | IP de la VM2 (`10.79.9.65`) | IP de la VM1 (`10.79.9.66`) |
| `virtual_ipaddress` | IP virtual (`10.79.9.100/19`) | La misma IP virtual |
| `interface` | Interfaz de red (`enp0s3`) | Interfaz de red |

La interfaz se consulta con `ip a`.

### 4. Kafka - `kafka/docker-compose.yml`

Si las APIs o el consumidor corren en otra máquina, cambiar `localhost` por la IP del host de Kafka:

```yaml
KAFKA_ADVERTISED_LISTENERS: PLAINTEXT://IP_KAFKA:9092
```

### 5. App Flutter - `app_flutter/lib/config.dart`

Apuntar a la IP virtual de Keepalived (o a la IP de NGINX si no se usa Keepalived):

```dart
const String baseUrl = 'http://10.79.9.100';
```

## Levantar el proyecto

### Base de datos PostgreSQL (Supabase)

1. Crear un proyecto en [Supabase](https://supabase.com).
2. Abrir **SQL Editor** y ejecutar, en este orden, el contenido de:
   - `base_datos/01_esquema.sql`
   - `base_datos/02_datos.sql`
3. Copiar la cadena de conexión desde **Project Settings > Database > Connection string** y ponerla en `DATABASE_URL` de cada `.env`.

### MongoDB (Atlas)

1. Crear un cluster en [MongoDB Atlas](https://www.mongodb.com/atlas).
2. En **Database Access**, crear un usuario con su contraseña.
3. En **Network Access**, agregar la IP de las máquinas donde corren `api_pedidos` y el consumidor de Kafka.
4. Copiar la cadena de conexión desde **Connect > Drivers** y ponerla en `MONGO_URI` de `api_pedidos/.env` y `kafka/consumidor/.env`.

### Kafka

```bash
cd kafka
docker compose up -d
```

### Servicios Python

En cada carpeta (`api_pedidos`, `api_inventario`, `api_logistica`, `facturacion_soap`, `kafka/consumidor`):

```bash
python -m venv venv
source venv/bin/activate        # Windows: venv\Scripts\activate
pip install -r requirements.txt
```

Luego, cada uno en su propia terminal:

```bash
cd api_pedidos && python app.py 5001
cd api_pedidos && python app.py 5002
cd api_inventario && python app.py
cd facturacion_soap && python app.py
cd api_logistica && python app.py
cd kafka/consumidor && python consumidor.py
```

### NGINX

```bash
sudo cp nginx/distristore.conf /etc/nginx/conf.d/distristore.conf
sudo nginx -t
sudo systemctl restart nginx
```

### Keepalived

En la VM1:

```bash
sudo cp keepalived/keepalived_vm1.conf /etc/keepalived/keepalived.conf
sudo systemctl restart keepalived
```

En la VM2:

```bash
sudo cp keepalived/keepalived_vm2.conf /etc/keepalived/keepalived.conf
sudo systemctl restart keepalived
```

### App Flutter

```bash
cd app_flutter
flutter pub get
flutter run
```
