import json
import os
from datetime import datetime, timezone
from time import sleep

from dotenv import load_dotenv
from kafka import KafkaConsumer
from kafka.errors import KafkaError
from pymongo import MongoClient


def consumir_eventos():
    load_dotenv()
    topico = os.getenv("KAFKA_TOPICO", "pedidos-confirmados")
    servidor = os.getenv("KAFKA_SERVIDOR", "localhost:9092")

    with MongoClient(os.environ["MONGO_URI"]) as cliente_mongo:
        coleccion = cliente_mongo["distristore"]["historial_pedidos"]
        coleccion.create_index("pedido_id", unique=True)

        while True:
            try:
                consumidor = KafkaConsumer(
                    topico,
                    bootstrap_servers=servidor,
                    group_id="historial-mongo",
                    auto_offset_reset="earliest",
                    value_deserializer=lambda valor: json.loads(valor.decode("utf-8")),
                )
                break
            except KafkaError:
                print("Kafka no disponible, reintentando en 5 segundos", flush=True)
                sleep(5)
        try:
            print(f"Escuchando eventos en {topico}")
            for mensaje in consumidor:
                evento = mensaje.value
                coleccion.update_one(
                    {"pedido_id": evento["pedido_id"]},
                    {
                        "$set": {
                            **evento,
                            "ultimo_evento": evento["tipo"],
                            "actualizado": datetime.now(timezone.utc).isoformat(),
                        }
                    },
                    upsert=True,
                )
                print(f"Evento procesado: {evento['tipo']} para el pedido {evento['pedido_id']}")
        finally:
            consumidor.close()


if __name__ == "__main__":
    try:
        consumir_eventos()
    except KeyboardInterrupt:
        print("Consumidor detenido")
