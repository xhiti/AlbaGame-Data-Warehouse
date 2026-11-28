/*
    AlbaGame OLTP - reference data
    ---------------------------------------------------------------------------
    Small, hand-written master data. Keys are inserted explicitly so that every
    build produces the same rows and the tests can refer to them.

    All people, e-mail addresses and phone numbers are synthetic.
*/
USE AlbaGameOLTP;
GO

SET NOCOUNT ON;
GO

-- country --------------------------------------------------------------------
SET IDENTITY_INSERT dbo.country ON;

INSERT INTO dbo.country (country_id, country_name)
VALUES
    (1, N'Japan'),
    (2, N'United States'),
    (3, N'Germany'),
    (4, N'United Kingdom'),
    (5, N'Singapore'),
    (6, N'Netherlands'),
    (7, N'France'),
    (8, N'Italy'),
    (9, N'China'),
    (10, N'Denmark');

SET IDENTITY_INSERT dbo.country OFF;
GO

-- city -----------------------------------------------------------------------
SET IDENTITY_INSERT dbo.city ON;

INSERT INTO dbo.city (city_id, city_name)
VALUES
    (1, N'Berat'),
    (2, N'Dibër'),
    (3, N'Durrës'),
    (4, N'Elbasan'),
    (5, N'Fier'),
    (6, N'Lushnjë'),
    (7, N'Gjirokastër'),
    (8, N'Korçë'),
    (9, N'Pogradec'),
    (10, N'Kukës'),
    (11, N'Lezhë'),
    (12, N'Shkodër'),
    (13, N'Tiranë'),
    (14, N'Vlorë'),
    (15, N'Sarandë');

SET IDENTITY_INSERT dbo.city OFF;
GO

-- branch and store -----------------------------------------------------------
SET IDENTITY_INSERT dbo.branch ON;

INSERT INTO dbo.branch (branch_id, branch_name, branch_type)
VALUES
    (1, N'Selvia', 'Distributor'),
    (2, N'TEG', 'Full outlet'),
    (3, N'Blloku', 'Full outlet'),
    (4, N'Rruga e Kavajës', 'Distributor');

SET IDENTITY_INSERT dbo.branch OFF;
GO

SET IDENTITY_INSERT dbo.store ON;

INSERT INTO dbo.store (store_id, branch_id, store_name, address, phone)
VALUES
    (1, 1, N'AlbaGame Selvia', N'Rruga e Saraçëve, 1001 Tiranë', '+355 00 000 0101'),
    (2, 2, N'AlbaGame TEG', N'Tirana East Gate, Rruga e Elbasanit km 5, Tiranë', '+355 00 000 0102'),
    (3, 3, N'AlbaGame Blloku', N'Rruga Dëshmorët e 4 Shkurtit, 1001 Tiranë', '+355 00 000 0103'),
    (4, 4, N'AlbaGame Rruga e Kavajës', N'Rruga Mujo Ulqinaku, Tiranë', '+355 00 000 0104');

SET IDENTITY_INSERT dbo.store OFF;
GO

-- category -------------------------------------------------------------------
SET IDENTITY_INSERT dbo.category ON;

INSERT INTO dbo.category (category_id, category_name, department)
VALUES
    (1, N'PlayStation 5', N'Video Games'),
    (2, N'PlayStation 4', N'Video Games'),
    (3, N'Xbox Series X', N'Video Games'),
    (4, N'Xbox One', N'Video Games'),
    (5, N'Nintendo Switch', N'Video Games'),
    (6, N'PC Gaming', N'Video Games'),
    (7, N'Digital & Downloads', N'Video Games'),
    (8, N'PC Peripherals', N'Electronics & Computers'),
    (9, N'Gaming Furniture', N'Electronics & Computers'),
    (10, N'Audio', N'Electronics & Computers'),
    (11, N'Storage', N'Electronics & Computers'),
    (12, N'Networking', N'Electronics & Computers'),
    (13, N'Chargers & Adapters', N'Electronics & Computers'),
    (14, N'Smart Devices', N'Electronics & Computers'),
    (15, N'Cameras', N'Electronics & Computers'),
    (16, N'Building Sets', N'Hobby & Toys'),
    (17, N'Arts & Crafts', N'Hobby & Toys'),
    (18, N'Board Games', N'Hobby & Toys'),
    (19, N'Action Figures', N'Hobby & Toys'),
    (20, N'Sports & Outdoor', N'Hobby & Toys');

SET IDENTITY_INSERT dbo.category OFF;
GO

-- supplier -------------------------------------------------------------------
SET IDENTITY_INSERT dbo.supplier ON;

INSERT INTO dbo.supplier (supplier_id, supplier_name, brand, country_id)
VALUES
    (1, N'Nintendo', N'Nintendo', 1),
    (2, N'Sony', N'PlayStation', 1),
    (3, N'Microsoft', N'Xbox', 2),
    (4, N'Razer', N'Razer', 5),
    (5, N'Trust International', N'Trust Gaming', 6),
    (6, N'Redragon', N'Redragon', 9),
    (7, N'Sega', N'Sega', 1),
    (8, N'Fujifilm', N'Instax', 1),
    (9, N'Nacon', N'Nacon', 7),
    (10, N'LDNIO', N'LDNIO', 9),
    (11, N'Capcom', N'Capcom', 1),
    (12, N'Amazon', N'Amazon Devices', 2),
    (13, N'Razor USA', N'Razor', 2),
    (14, N'Hasbro', N'Play-Doh', 2),
    (15, N'LEGO Group', N'LEGO', 10),
    (16, N'Epic Games', N'Fortnite', 2),
    (17, N'Square Enix', N'Square Enix', 1);

SET IDENTITY_INSERT dbo.supplier OFF;
GO

-- product --------------------------------------------------------------------
SET IDENTITY_INSERT dbo.product ON;

INSERT INTO dbo.product
    (product_id, product_name, description, category_id, supplier_id, list_price, stock_quantity, listed_on)
VALUES
    (1, N'Nintendo Switch Console Mario Red & Blue Edition', N'Hybrid console, special edition', 5, 1, 397.00, 100, '20191201'),
    (2, N'PlayStation VR Headset', N'Virtual-reality headset for PlayStation 4', 2, 2, 245.00, 50, '20191201'),
    (3, N'Trust GXT 712 Resto Pro Gaming Chair', N'Ergonomic gaming chair', 9, 5, 327.00, 20, '20191201'),
    (4, N'Razer BlackWidow V3 Mechanical Keyboard', N'Mechanical keyboard, green switches', 8, 4, 151.00, 30, '20191201'),
    (5, N'Redragon Ivy GCP500 Cooling Pad', N'Laptop cooling pad', 8, 6, 28.00, 62, '20191201'),
    (6, N'Redragon Pandora H350 RGB Headset', N'Wired gaming headset', 10, 6, 32.00, 71, '20191201'),
    (7, N'Redragon Quasar 2 GM200 Microphone', N'USB condenser microphone', 10, 6, 43.00, 55, '20191201'),
    (8, N'Puyo Puyo Tetris 2 (PS4)', N'Puzzle game', 2, 7, 31.00, 84, '20191201'),
    (9, N'Puyo Puyo Tetris 2 (Xbox Series X)', N'Puzzle game', 3, 7, 35.00, 67, '20191201'),
    (10, N'Puyo Puyo Tetris 2 (PS5)', N'Puzzle game', 1, 7, 40.00, 93, '20191201'),
    (11, N'Instax Square Rainbow Film', N'Instant film, 10 exposures', 15, 8, 15.00, 58, '20191201'),
    (12, N'Instax Mini 11 Camera Sky Blue Bundle', N'Instant camera bundle', 15, 8, 127.00, 76, '20191201'),
    (13, N'Nacon PCCH-310 Gaming Chair', N'Entry-level gaming chair', 9, 9, 147.00, 52, '20191201'),
    (14, N'Razer Ripsaw HD Capture Card', N'Game capture card', 8, 4, 176.00, 88, '20191201'),
    (15, N'Xbox Wireless Controller with USB-C Cable', N'Wireless controller for Xbox Series X', 3, 3, 77.00, 64, '20191201'),
    (16, N'LDNIO 4-Port USB Charger 22W', N'Desktop USB charger with LED lamp', 13, 10, 16.00, 97, '20191201'),
    (17, N'Resident Evil 6 PlayStation Hits (PS4)', N'Action game', 2, 11, 20.00, 59, '20191201'),
    (18, N'Amazon Fire HD 8 Tablet 64GB', N'8-inch tablet', 14, 12, 151.00, 73, '20191201'),
    (19, N'Amazon Kindle 6-inch 8GB', N'E-reader', 14, 12, 131.00, 81, '20191201'),
    (20, N'Razor Power Core E90 Electric Scooter', N'Electric scooter for kids', 20, 13, 155.00, 66, '20191201'),
    (21, N'Play-Doh Kitchen Creations Grocery Goodies', N'Modelling compound play set', 17, 14, 22.00, 90, '20191201'),
    (22, N'LEGO Minifigure Display Case', N'Display case for minifigures', 16, 15, 25.00, 54, '20191201'),
    (23, N'LEGO Marvel Avengers Helicarrier 76153', N'Building set', 16, 15, 139.00, 79, '20191201'),
    (24, N'Fortnite: The Last Laugh Bundle (PS5)', N'Game content bundle', 1, 16, 39.00, 68, '20191201'),
    (25, N'PlayStation 5 Console', N'Home console, disc edition', 1, 2, 508.00, 50, '20191201'),
    (26, N'DualSense Wireless Controller', N'Wireless controller for PlayStation 5', 1, 2, 73.00, 85, '20191201'),
    (27, N'PlayStation 5 HD Camera', N'1080p camera for PlayStation 5', 1, 2, 61.00, 57, '20191201'),
    (28, N'Marvel''s Spider-Man: Miles Morales (PS5)', N'Action-adventure game', 1, 2, 61.00, 92, '20191201'),
    (29, N'Final Fantasy XVI (PS5)', N'Action role-playing game', 1, 17, 73.00, 61, '20191201');

SET IDENTITY_INSERT dbo.product OFF;
GO

-- customer -------------------------------------------------------------------
SET IDENTITY_INSERT dbo.customer ON;

INSERT INTO dbo.customer
    (customer_id, first_name, last_name, email, phone, address, postal_code, city_id, registered_on)
VALUES
    (1, N'Arben', N'Hoxha', N'arben.hoxha@example.com', '+355 00 000 0001', N'Rruga e Kavajës 45', '1001', 13, '20190114'),
    (2, N'Elira', N'Shehu', N'elira.shehu@example.com', '+355 00 000 0002', N'Rruga Myslym Shyri 12', '1001', 13, '20190129'),
    (3, N'Dritan', N'Leka', N'dritan.leka@example.com', '+355 00 000 0003', N'Rruga Aleksandër Goga 8', '2001', 3, '20190212'),
    (4, N'Blerina', N'Gjoka', N'blerina.gjoka@example.com', '+355 00 000 0004', N'Rruga e Durrësit 101', '1001', 13, '20190227'),
    (5, N'Genti', N'Marku', N'genti.marku@example.com', '+355 00 000 0005', N'Rruga Kolë Idromeno 21', '4001', 12, '20190313'),
    (6, N'Anila', N'Prifti', N'anila.prifti@example.com', '+355 00 000 0006', N'Rruga Sadik Zotaj 5', '9401', 14, '20190328'),
    (7, N'Ilir', N'Dervishi', N'ilir.dervishi@example.com', '+355 00 000 0007', N'Rruga Thoma Kalefi 17', '3001', 4, '20190411'),
    (8, N'Mirela', N'Kola', N'mirela.kola@example.com', '+355 00 000 0008', N'Rruga Sami Frashëri 30', '1001', 13, '20190426'),
    (9, N'Besnik', N'Çela', N'besnik.cela@example.com', '+355 00 000 0009', N'Bulevardi Republika 9', '7001', 8, '20190510'),
    (10, N'Valbona', N'Meta', N'valbona.meta@example.com', '+355 00 000 0010', N'Rruga Jakov Xoxa 14', '9301', 5, '20190525'),
    (11, N'Ermal', N'Basha', N'ermal.basha@example.com', '+355 00 000 0011', N'Rruga Hoxha Tahsim 62', '1001', 13, '20190608'),
    (12, N'Jonida', N'Gjini', N'jonida.gjini@example.com', '+355 00 000 0012', N'Rruga Egnatia 27', '2001', 3, '20190623'),
    (13, N'Klodian', N'Biba', N'klodian.biba@example.com', '+355 00 000 0013', N'Rruga Luigj Gurakuqi 3', '4501', 11, '20190707'),
    (14, N'Rovena', N'Duka', N'rovena.duka@example.com', '+355 00 000 0014', N'Rruga e Elbasanit 88', '1001', 13, '20190722'),
    (15, N'Altin', N'Sula', N'altin.sula@example.com', '+355 00 000 0015', N'Rruga Antipatrea 11', '5001', 1, '20190805'),
    (16, N'Entela', N'Zeneli', N'entela.zeneli@example.com', '+355 00 000 0016', N'Rruga Gjin Zenebisi 6', '6001', 7, '20190820'),
    (17, N'Fatjon', N'Muça', N'fatjon.muca@example.com', '+355 00 000 0017', N'Rruga Bardhyl 40', '1001', 13, '20190903'),
    (18, N'Ornela', N'Kuka', N'ornela.kuka@example.com', '+355 00 000 0018', N'Rruga Reshit Çollaku 19', '7301', 9, '20190918'),
    (19, N'Gentian', N'Lala', N'gentian.lala@example.com', '+355 00 000 0019', N'Rruga Dituria 2', '8501', 10, '20191002'),
    (20, N'Suela', N'Hysa', N'suela.hysa@example.com', '+355 00 000 0020', N'Rruga Skënderbeu 33', '9701', 15, '20191017'),
    (21, N'Erjon', N'Toska', N'erjon.toska@example.com', '+355 00 000 0021', N'Rruga e Dibrës 150', '1001', 13, '20191031'),
    (22, N'Albana', N'Karaj', N'albana.karaj@example.com', '+355 00 000 0022', N'Rruga Kongresi i Lushnjës 7', '9001', 6, '20191115'),
    (23, N'Sokol', N'Bregu', N'sokol.bregu@example.com', '+355 00 000 0023', N'Bulevardi Elez Isufi 24', '8301', 2, '20191129'),
    (24, N'Denisa', N'Nika', N'denisa.nika@example.com', '+355 00 000 0024', N'Rruga Marin Barleti 13', '4001', 12, '20191214'),
    (25, N'Renato', N'Malaj', N'renato.malaj@example.com', '+355 00 000 0025', N'Rruga Pelivan Leskaj 16', '9401', 14, '20191228');

SET IDENTITY_INSERT dbo.customer OFF;
GO
