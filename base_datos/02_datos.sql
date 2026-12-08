BEGIN;

INSERT INTO sucursales (id, nombre, ciudad, direccion, latitud, longitud) VALUES
    (1, 'Sucursal Ambato', 'Ambato', 'Av. Cevallos y Juan Montalvo', -1.249100, -78.616800),
    (2, 'Sucursal Quito', 'Quito', 'Av. Amazonas y Naciones Unidas', -0.180700, -78.467800),
    (3, 'Sucursal Guayaquil', 'Guayaquil', 'Av. Nueve de Octubre y Boyaca', -2.189400, -79.889100),
    (4, 'Sucursal Cuenca', 'Cuenca', 'Av. Remigio Crespo y Loja', -2.900100, -79.005900);

INSERT INTO categorias (id, nombre) VALUES
    (1, 'Tecnologia'),
    (2, 'Hogar'),
    (3, 'Oficina');

INSERT INTO productos (id, categoria_id, nombre, precio) VALUES
    (1, 1, 'Raton inalambrico', 15.90),
    (2, 1, 'Teclado USB', 24.50),
    (3, 1, 'Monitor de 24 pulgadas', 139.99),
    (4, 1, 'Audifonos Bluetooth', 32.75),
    (5, 2, 'Licuadora de 1,5 litros', 42.00),
    (6, 2, 'Hervidor electrico', 23.90),
    (7, 2, 'Lampara de mesa', 18.50),
    (8, 2, 'Juego de toallas', 26.00),
    (9, 3, 'Resma de papel A4', 5.25),
    (10, 3, 'Archivador de palanca', 4.80),
    (11, 3, 'Grapadora metalica', 8.90),
    (12, 3, 'Silla de oficina', 89.00);

INSERT INTO clientes (id, cedula, nombres, correo, telefono) VALUES
    (1, '1803456781', 'Daniela Chango', 'daniela.chango@example.com', '0990000001'),
    (2, '1704321560', 'Andres Toapanta', 'andres.toapanta@example.com', '0990000002'),
    (3, '0923456784', 'Valeria Vera', 'valeria.vera@example.com', '0990000003'),
    (4, '0104567896', 'Mateo Quizhpe', 'mateo.quizhpe@example.com', '0990000004'),
    (5, '1105678902', 'Sofia Cueva', 'sofia.cueva@example.com', '0990000005');

INSERT INTO inventarios (sucursal_id, producto_id, stock) VALUES
    (1, 1, 18),
    (1, 2, 0),
    (1, 3, 10),
    (1, 4, 8),
    (1, 5, 5),
    (1, 6, 12),
    (1, 7, 16),
    (1, 8, 0),
    (1, 9, 9),
    (1, 10, 14),
    (1, 11, 7),
    (1, 12, 1),

    (2, 1, 27),
    (2, 2, 20),
    (2, 3, 15),
    (2, 4, 11),
    (2, 5, 8),
    (2, 6, 17),
    (2, 7, 19),
    (2, 8, 13),
    (2, 9, 6),
    (2, 10, 21),
    (2, 11, 10),
    (2, 12, 0),

    (3, 1, 22),
    (3, 2, 12),
    (3, 3, 9),
    (3, 4, 0),
    (3, 5, 13),
    (3, 6, 7),
    (3, 7, 24),
    (3, 8, 6),
    (3, 9, 14),
    (3, 10, 16),
    (3, 11, 8),
    (3, 12, 0),

    (4, 1, 13),
    (4, 2, 9),
    (4, 3, 0),
    (4, 4, 5),
    (4, 5, 11),
    (4, 6, 6),
    (4, 7, 14),
    (4, 8, 10),
    (4, 9, 4),
    (4, 10, 12),
    (4, 11, 15),
    (4, 12, 0);

INSERT INTO pedidos (
    id, cliente_id, sucursal_id, total, distancia_km, estado,
    direccion_destino, latitud_destino, longitud_destino
) VALUES
    (1, 1, 1, 37.05, 0.42, 'PENDIENTE_FACTURA', 'Sucre y Mariano Eguez', -1.250600, -78.613300),
    (2, 2, 2, 90.00, 0.49, 'PENDIENTE_FACTURA', 'Av. Portugal y Av. Republica de El Salvador', -0.183900, -78.464800),
    (3, 3, 3, 42.85, 0.38, 'PENDIENTE_FACTURA', 'Malecon Simon Bolivar y Loja', -2.187000, -79.886700);

INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio, subtotal) VALUES
    (1, 1, 2, 15.90, 31.80),
    (1, 9, 1, 5.25, 5.25),
    (2, 2, 1, 24.50, 24.50),
    (2, 4, 2, 32.75, 65.50),
    (3, 6, 1, 23.90, 23.90),
    (3, 9, 1, 5.25, 5.25),
    (3, 11, 1, 8.90, 8.90),
    (3, 10, 1, 4.80, 4.80);

INSERT INTO usuarios (nombre, correo, password_hash, rol, cliente_id) VALUES
    ('Administrador', 'admin@distristore.com', 'pbkdf2:sha256:1000000$KUqPmW6OQZcG89N7$a36d409d7fb409c260a3f2bce9e7b7efd46a878294e7a126b890f83ec1069b45', 'admin', NULL),
    ('Cliente Demo', 'cliente@distristore.com', 'pbkdf2:sha256:1000000$6xh7x7g9769ddlSQ$6e84642a8dcafcf2064c1eb37a707f19d625d4549afe9a2c9a1ef64607f4277b', 'cliente', 1),
    ('Cliente Dos', 'cliente2@distristore.com', 'pbkdf2:sha256:1000000$6xh7x7g9769ddlSQ$6e84642a8dcafcf2064c1eb37a707f19d625d4549afe9a2c9a1ef64607f4277b', 'cliente', 2);

SELECT setval(pg_get_serial_sequence('sucursales', 'id'), MAX(id)) FROM sucursales;
SELECT setval(pg_get_serial_sequence('categorias', 'id'), MAX(id)) FROM categorias;
SELECT setval(pg_get_serial_sequence('productos', 'id'), MAX(id)) FROM productos;
SELECT setval(pg_get_serial_sequence('clientes', 'id'), MAX(id)) FROM clientes;
SELECT setval(pg_get_serial_sequence('pedidos', 'id'), MAX(id)) FROM pedidos;

COMMIT;
