import json
import os

from kafka import KafkaProducer

productor = None


def publicar_evento(evento):
    global productor
    if productor is None:
        productor = KafkaProducer(
            bootstrap_servers=os.getenv("KAFKA_SERVIDOR"),
            value_serializer=lambda valor: json.dumps(valor).encode("utf-8"),
            max_block_ms=5000,
        )
    topico = os.getenv("KAFKA_TOPICO", "pedidos-confirmados")
    envio = productor.send(topico, evento)
    productor.flush(timeout=5)
    envio.get(timeout=5)
