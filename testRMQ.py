import pika

connection = pika.BlockingConnection(
    pika.URLParameters('amqp://rmq_admin:xbuTJqngDuayQrP5uKY8kBhf@34.66.58.136:5672')
)
channel = connection.channel()
print("Connected to RabbitMQ successfully!")
connection.close()