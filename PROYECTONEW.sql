USE master;
IF DB_ID('MantenimientoIndustrial') IS NOT NULL
BEGIN
    ALTER DATABASE MantenimientoIndustrial SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE MantenimientoIndustrial;
END

CREATE DATABASE MantenimientoIndustrial;
USE MantenimientoIndustrial;

-- SEGURIDAD Y CIFRADO 
CREATE MASTER KEY ENCRYPTION BY PASSWORD = 'Mantenimiento$Fuerte';
CREATE CERTIFICATE CertificadoDatos WITH SUBJECT = 'certificado para cifrar notas tecnicas';
CREATE SYMMETRIC KEY ClaveDatos WITH ALGORITHM = AES_256 ENCRYPTION BY CERTIFICATE CertificadoDatos;

-- TABLAS
CREATE TABLE Areas (
    IdArea INT IDENTITY(1,1) PRIMARY KEY,
    Nombre NVARCHAR(80) NOT NULL UNIQUE
);

CREATE TABLE Equipos (
    IdEquipo INT IDENTITY(1,1) PRIMARY KEY,
    IdArea INT NOT NULL,
    Codigo VARCHAR(20) NOT NULL UNIQUE,
    Estado VARCHAR(20) NOT NULL DEFAULT 'Operativo' CHECK (Estado IN ('Operativo','En mantenimiento')),
    FOREIGN KEY (IdArea) REFERENCES Areas(IdArea)
);

CREATE TABLE Tecnicos (
    IdTecnico INT IDENTITY(1,1) PRIMARY KEY,
    Nombre NVARCHAR(100) NOT NULL,
    Correo VARCHAR(150) NOT NULL,
    Activo BIT NOT NULL DEFAULT 1
);

CREATE SEQUENCE seq_FolioOrden AS BIGINT START WITH 100 INCREMENT BY 1 NO CYCLE;

CREATE TABLE Ordenes (
    IdOrden INT IDENTITY(1,1) PRIMARY KEY,
    Folio BIGINT NOT NULL UNIQUE DEFAULT (NEXT VALUE FOR seq_FolioOrden),
    IdEquipo INT NOT NULL,
    IdTecnico INT NULL,
    Apertura DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    Cierre DATETIME2 NULL,
    Estado VARCHAR(20) NOT NULL DEFAULT 'Abierta' CHECK (Estado IN ('Abierta','Asignada','Cerrada')),
    Prioridad TINYINT NOT NULL CHECK (Prioridad BETWEEN 1 AND 3),
    DescripcionFalla NVARCHAR(250) NOT NULL,
    FOREIGN KEY (IdEquipo) REFERENCES Equipos(IdEquipo),
    FOREIGN KEY (IdTecnico) REFERENCES Tecnicos(IdTecnico)
);

CREATE TABLE Intervenciones (
    IdIntervencion INT IDENTITY(1,1) PRIMARY KEY,
    IdOrden INT NOT NULL UNIQUE,
    Fecha DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    FOREIGN KEY (IdOrden) REFERENCES Ordenes(IdOrden)
);

CREATE TABLE IntervencionesNotas (
    IdIntervencion INT PRIMARY KEY,
    Diagnostico VARBINARY(8000) NOT NULL,
    NotaTecnica VARBINARY(8000) NOT NULL,
    FOREIGN KEY (IdIntervencion) REFERENCES Intervenciones(IdIntervencion)
);

CREATE TABLE Repuestos (
    IdRepuesto INT IDENTITY(1,1) PRIMARY KEY,
    SKU VARCHAR(30) NOT NULL UNIQUE,
    Descripcion NVARCHAR(100) NOT NULL,
    Existencia INT NOT NULL CHECK (Existencia >= 0)
);

CREATE TABLE Consumos (
    IdConsumo INT IDENTITY(1,1) PRIMARY KEY,
    IdIntervencion INT NOT NULL,
    IdRepuesto INT NOT NULL,
    Cantidad INT NOT NULL CHECK (Cantidad > 0),
    FOREIGN KEY (IdIntervencion) REFERENCES Intervenciones(IdIntervencion),
    FOREIGN KEY (IdRepuesto) REFERENCES Repuestos(IdRepuesto)
);

CREATE TABLE Usuarios (
    IdUsuario INT IDENTITY(1,1) PRIMARY KEY,
    NombreUsuario VARCHAR(50) NOT NULL UNIQUE,
    PasswordHash VARCHAR(255) NOT NULL,
    Rol VARCHAR(20) NOT NULL CHECK (Rol IN ('Administrador','Supervisor','Tecnico')),
    IdTecnico INT NULL,
    FOREIGN KEY (IdTecnico) REFERENCES Tecnicos(IdTecnico)
);

-- AUDITORÍA
CREATE TABLE AuditoriaOrdenes (
    IdAuditoria INT IDENTITY(1,1) PRIMARY KEY,
    IdOrden INT,
    Operacion VARCHAR(10),
    Fecha DATETIME DEFAULT GETDATE(),
    Usuario SYSNAME DEFAULT ORIGINAL_LOGIN(),
    EstadoAnterior VARCHAR(20),
    EstadoNuevo VARCHAR(20),
    TecnicoAnterior INT,
    TecnicoNuevo INT,
    PrioridadAnterior INT,
    PrioridadNueva INT
);

CREATE TABLE AuditoriaIntervenciones (
    IdAuditoria INT IDENTITY(1,1) PRIMARY KEY,
    IdIntervencion INT,
    IdOrden INT,
    Operacion VARCHAR(10),
    Fecha DATETIME DEFAULT GETDATE(),
    Usuario SYSNAME DEFAULT ORIGINAL_LOGIN(),
    FechaAnterior DATETIME2,
    FechaNueva DATETIME2
);

CREATE TABLE AuditoriaRepuestos (
    IdAuditoria INT IDENTITY(1,1) PRIMARY KEY,
    IdRepuesto INT,
    SKU VARCHAR(30),
    Operacion VARCHAR(10),
    Fecha DATETIME DEFAULT GETDATE(),
    Usuario SYSNAME DEFAULT ORIGINAL_LOGIN(),
    ExistenciaAnterior INT,
    ExistenciaNueva INT
);

CREATE TABLE Errores (
    IdError INT IDENTITY(1,1) PRIMARY KEY,
    Fecha DATETIME DEFAULT GETDATE(),
    Usuario SYSNAME DEFAULT ORIGINAL_LOGIN(),
    Procedimiento VARCHAR(100),
    NumeroError INT,
    Mensaje NVARCHAR(500)
);

-- DATOS INICIALES
INSERT INTO Areas (Nombre) VALUES
('Ensamble'), ('Pintura'), ('Empaque'), ('Corte'), ('Soldadura');

INSERT INTO Equipos (IdArea, Codigo, Estado) VALUES
(1, 'ENS-01', 'En mantenimiento'),
(1, 'ENS-02', 'Operativo'),
(2, 'PIN-01', 'Operativo'),
(2, 'PIN-02', 'Operativo'),
(3, 'EMP-01', 'Operativo'),
(3, 'EMP-02', 'En mantenimiento'),
(4, 'COR-01', 'Operativo'),
(4, 'COR-02', 'Operativo'),
(5, 'SOL-01', 'Operativo'),
(5, 'SOL-02', 'En mantenimiento');

INSERT INTO Tecnicos (Nombre, Correo, Activo) VALUES
('Ximena Gomez', 'ximenagomez@industria.com', 0),
('Gabriel Salas', 'gabrielsalas@industria.com', 1),
('Camila Castillo', 'camilacastillo@industria.com', 1);

INSERT INTO Ordenes (IdEquipo, IdTecnico, Estado, Prioridad, DescripcionFalla) VALUES
(1, 2, 'Asignada', 3, 'Falla en servo motor de brazo ensamblador'),
(6, 3, 'Asignada', 2, 'Atasco recurrente en banda de empaque'),
(10, NULL, 'Abierta', 3, 'Cortocircuito en antorcha de soldadura'),
(3, NULL, 'Abierta', 1, 'Obstrucción leve en boquilla de pintura');

INSERT INTO Ordenes (IdEquipo, IdTecnico, Apertura, Cierre, Estado, Prioridad, DescripcionFalla) VALUES
(1, 2, '2026-01-10', '2026-01-12', 'Cerrada', 1, 'Falla en motor principal'),
(1, 3, '2026-02-03', '2026-02-04', 'Cerrada', 2, 'Falla en servo motor'),
(1, 2, '2026-03-05', '2026-03-06', 'Cerrada', 1, 'Sobrecalentamiento de brazo'),
(2, 3, '2026-01-20', '2026-01-21', 'Cerrada', 2, 'Falla en sensor de posición'),
(2, 2, '2026-03-15', '2026-03-16', 'Cerrada', 3, 'Desajuste de herramienta'),
(6, 3, '2026-02-14', '2026-02-15', 'Cerrada', 2, 'Atasco en banda'),
(10, 2, '2026-03-02', '2026-03-03', 'Cerrada', 3, 'Desgaste de electrodo');

-- Una intervención por cada orden cerrada (antes estaba duplicado y fallaba)
INSERT INTO Intervenciones (IdOrden, Fecha)
SELECT IdOrden, Apertura FROM Ordenes WHERE Estado = 'Cerrada';

OPEN SYMMETRIC KEY ClaveDatos DECRYPTION BY CERTIFICATE CertificadoDatos;
INSERT INTO IntervencionesNotas (IdIntervencion, Diagnostico, NotaTecnica)
SELECT IdIntervencion,
    ENCRYPTBYKEY(KEY_GUID('ClaveDatos'), N'Diagnóstico histórico'),
    ENCRYPTBYKEY(KEY_GUID('ClaveDatos'), N'Reparación completada sin repuestos')
FROM Intervenciones;
CLOSE SYMMETRIC KEY ClaveDatos;

INSERT INTO Repuestos (SKU, Descripcion, Existencia) VALUES
('ROD-6205', 'Rodamiento Industrial SKF 6205', 3),
('VAL-NEU-12', 'Válvula Neumática 5/2 Vías', 10),
('SEN-OPT-05', 'Sensor Óptico de Barrera', 15),
('BOQ-PIN-02', 'Boquilla Pulverizadora Alta Presión', 8);

-- ÍNDICES
CREATE INDEX IX_Tecnicos_Correo ON Tecnicos(Correo);
CREATE INDEX IX_Ordenes_Estado_Apertura ON Ordenes(Estado, Apertura) INCLUDE (IdEquipo, IdTecnico, Prioridad);

-- TRIGGERS (cada uno necesita su propio lote, por eso los GO)
CREATE TRIGGER trg_Ordenes_Insercion ON Ordenes AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaOrdenes (IdOrden, Operacion, EstadoNuevo, TecnicoNuevo, PrioridadNueva)
    SELECT IdOrden, 'INSERT', Estado, IdTecnico, Prioridad FROM inserted;
END

CREATE TRIGGER trg_Ordenes_Actualizacion ON Ordenes AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaOrdenes (IdOrden, Operacion, EstadoAnterior, EstadoNuevo,
        TecnicoAnterior, TecnicoNuevo, PrioridadAnterior, PrioridadNueva)
    SELECT i.IdOrden, 'UPDATE', d.Estado, i.Estado, d.IdTecnico, i.IdTecnico, d.Prioridad, i.Prioridad
    FROM inserted i INNER JOIN deleted d ON i.IdOrden = d.IdOrden;
END

CREATE TRIGGER trg_Ordenes_Eliminacion ON Ordenes AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaOrdenes (IdOrden, Operacion, EstadoAnterior, TecnicoAnterior, PrioridadAnterior)
    SELECT IdOrden, 'DELETE', Estado, IdTecnico, Prioridad FROM deleted;
END

CREATE TRIGGER trg_Ordenes_EstadoEquipo ON Ordenes AFTER INSERT, UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE E
    SET Estado = CASE
        WHEN EXISTS (SELECT 1 FROM Ordenes O WHERE O.IdEquipo = E.IdEquipo AND O.Estado <> 'Cerrada')
            THEN 'En mantenimiento'
        ELSE 'Operativo'
    END
    FROM Equipos E
    WHERE E.IdEquipo IN (SELECT IdEquipo FROM inserted)
       OR E.IdEquipo IN (SELECT IdEquipo FROM deleted);
END

CREATE TRIGGER trg_Intervenciones_Insercion ON Intervenciones AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaIntervenciones (IdIntervencion, IdOrden, Operacion, FechaNueva)
    SELECT IdIntervencion, IdOrden, 'INSERT', Fecha FROM inserted;
END

CREATE TRIGGER trg_Intervenciones_Actualizacion ON Intervenciones AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaIntervenciones (IdIntervencion, IdOrden, Operacion, FechaAnterior, FechaNueva)
    SELECT i.IdIntervencion, i.IdOrden, 'UPDATE', d.Fecha, i.Fecha
    FROM inserted i INNER JOIN deleted d ON i.IdIntervencion = d.IdIntervencion;
END

CREATE TRIGGER trg_Intervenciones_Eliminacion ON Intervenciones AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaIntervenciones (IdIntervencion, IdOrden, Operacion, FechaAnterior)
    SELECT IdIntervencion, IdOrden, 'DELETE', Fecha FROM deleted;
END

CREATE TRIGGER trg_Repuestos_Insercion ON Repuestos AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaRepuestos (IdRepuesto, SKU, Operacion, ExistenciaNueva)
    SELECT IdRepuesto, SKU, 'INSERT', Existencia FROM inserted;
END

CREATE TRIGGER trg_Repuestos_Actualizacion ON Repuestos AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaRepuestos (IdRepuesto, SKU, Operacion, ExistenciaAnterior, ExistenciaNueva)
    SELECT i.IdRepuesto, i.SKU, 'UPDATE', d.Existencia, i.Existencia
    FROM inserted i INNER JOIN deleted d ON i.IdRepuesto = d.IdRepuesto;
END

CREATE TRIGGER trg_Repuestos_Eliminacion ON Repuestos AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AuditoriaRepuestos (IdRepuesto, SKU, Operacion, ExistenciaAnterior)
    SELECT IdRepuesto, SKU, 'DELETE', Existencia FROM deleted;
END

-- PROCEDIMIENTOS ALMACENADOS
CREATE PROCEDURE sp_AbrirOrden
    @IdEquipo INT,
    @Prioridad TINYINT,
    @DescripcionFalla NVARCHAR(250)
AS
BEGIN
    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM Equipos WHERE IdEquipo = @IdEquipo)
            THROW 50001, 'El equipo no existe.', 1;

        BEGIN TRANSACTION
            INSERT INTO Ordenes (Folio, IdEquipo, Prioridad, DescripcionFalla)
            VALUES (NEXT VALUE FOR seq_FolioOrden, @IdEquipo, @Prioridad, @DescripcionFalla);
        COMMIT TRANSACTION

        SELECT IdOrden, Folio, Estado FROM Ordenes WHERE IdOrden = SCOPE_IDENTITY();
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT INTO Errores (Procedimiento, NumeroError, Mensaje)
        VALUES ('sp_AbrirOrden', ERROR_NUMBER(), ERROR_MESSAGE());
        THROW;
    END CATCH
END

CREATE PROCEDURE sp_AsignarTecnico
    @IdOrden INT,
    @IdTecnico INT
AS
BEGIN
    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM Tecnicos WHERE IdTecnico = @IdTecnico AND Activo = 1)
            THROW 50003, 'Solo se puede asignar a un tecnico activo.', 1;
        IF NOT EXISTS (SELECT 1 FROM Ordenes WHERE IdOrden = @IdOrden AND Estado = 'Abierta')
            THROW 50002, 'La orden no existe o no esta abierta.', 1;

        BEGIN TRANSACTION
            UPDATE Ordenes SET IdTecnico = @IdTecnico, Estado = 'Asignada'
            WHERE IdOrden = @IdOrden AND Estado = 'Abierta';
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT INTO Errores (Procedimiento, NumeroError, Mensaje)
        VALUES ('sp_AsignarTecnico', ERROR_NUMBER(), ERROR_MESSAGE());
        THROW;
    END CATCH
END

CREATE PROCEDURE sp_CerrarOrden
    @IdOrden INT,
    @IdTecnico INT
AS
BEGIN
    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM Ordenes
                       WHERE IdOrden = @IdOrden AND IdTecnico = @IdTecnico AND Estado = 'Asignada')
            THROW 50004, 'La orden no esta asignada a este tecnico o no esta en estado Asignada.', 1;
        IF NOT EXISTS (SELECT 1 FROM Intervenciones WHERE IdOrden = @IdOrden)
            THROW 50005, 'El cierre requiere una intervencion documentada.', 1;

        BEGIN TRANSACTION
            UPDATE Ordenes SET Estado = 'Cerrada', Cierre = SYSDATETIME()
            WHERE IdOrden = @IdOrden;
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT INTO Errores (Procedimiento, NumeroError, Mensaje)
        VALUES ('sp_CerrarOrden', ERROR_NUMBER(), ERROR_MESSAGE());
        THROW;
    END CATCH
END

CREATE PROCEDURE sp_RegistrarIntervencionYCerrar
    @IdOrden INT,
    @IdTecnico INT,
    @Diagnostico NVARCHAR(2000),
    @NotaTecnica NVARCHAR(2000),
    @IdRepuesto INT = NULL,
    @Cantidad INT = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    DECLARE @IdIntervencion INT;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM Ordenes
                       WHERE IdOrden = @IdOrden AND IdTecnico = @IdTecnico AND Estado = 'Asignada')
            THROW 50004, 'La orden no esta asignada a este tecnico o no esta en estado Asignada.', 1;
        IF (@IdRepuesto IS NULL AND @Cantidad IS NOT NULL) OR (@IdRepuesto IS NOT NULL AND @Cantidad IS NULL)
            THROW 50006, 'Indica el repuesto y la cantidad, o ninguno de los dos.', 1;
        IF @Cantidad IS NOT NULL AND @Cantidad <= 0
            THROW 50007, 'La cantidad consumida debe ser positiva.', 1;

        BEGIN TRANSACTION
            OPEN SYMMETRIC KEY ClaveDatos DECRYPTION BY CERTIFICATE CertificadoDatos;

            INSERT INTO Intervenciones (IdOrden) VALUES (@IdOrden);
            SET @IdIntervencion = SCOPE_IDENTITY();

            INSERT INTO IntervencionesNotas (IdIntervencion, Diagnostico, NotaTecnica)
            VALUES (@IdIntervencion,
                    ENCRYPTBYKEY(KEY_GUID('ClaveDatos'), @Diagnostico),
                    ENCRYPTBYKEY(KEY_GUID('ClaveDatos'), @NotaTecnica));

            CLOSE SYMMETRIC KEY ClaveDatos;

            IF @IdRepuesto IS NOT NULL
            BEGIN
                UPDATE Repuestos SET Existencia = Existencia - @Cantidad
                WHERE IdRepuesto = @IdRepuesto AND Existencia >= @Cantidad;

                IF @@ROWCOUNT = 0
                    THROW 50008, 'Existencia insuficiente o repuesto inexistente. Se revierte la operacion.', 1;

                INSERT INTO Consumos (IdIntervencion, IdRepuesto, Cantidad)
                VALUES (@IdIntervencion, @IdRepuesto, @Cantidad);
            END

            UPDATE Ordenes SET Estado = 'Cerrada', Cierre = SYSDATETIME()
            WHERE IdOrden = @IdOrden;
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        CLOSE ALL SYMMETRIC KEYS;
        INSERT INTO Errores (Procedimiento, NumeroError, Mensaje)
        VALUES ('sp_RegistrarIntervencionYCerrar', ERROR_NUMBER(), ERROR_MESSAGE());
        THROW;
    END CATCH
END

CREATE PROCEDURE sp_ConsultarNotasSupervisor
    @IdOrden INT
WITH EXECUTE AS OWNER
AS
BEGIN
    OPEN SYMMETRIC KEY ClaveDatos DECRYPTION BY CERTIFICATE CertificadoDatos;

    SELECT O.Folio, I.IdIntervencion, I.Fecha,
        CONVERT(NVARCHAR(2000), DECRYPTBYKEY(N.Diagnostico)) AS Diagnostico,
        CONVERT(NVARCHAR(2000), DECRYPTBYKEY(N.NotaTecnica)) AS NotaTecnica
    FROM Ordenes O
    INNER JOIN Intervenciones I ON O.IdOrden = I.IdOrden
    INNER JOIN IntervencionesNotas N ON I.IdIntervencion = N.IdIntervencion
    WHERE O.IdOrden = @IdOrden;

    CLOSE SYMMETRIC KEY ClaveDatos;
END

CREATE PROCEDURE sp_ConsultarNotasTecnico
    @IdOrden INT,
    @IdTecnico INT
WITH EXECUTE AS OWNER
AS
BEGIN
    OPEN SYMMETRIC KEY ClaveDatos DECRYPTION BY CERTIFICATE CertificadoDatos;

    SELECT O.Folio, I.IdIntervencion, I.Fecha,
        CONVERT(NVARCHAR(2000), DECRYPTBYKEY(N.Diagnostico)) AS Diagnostico,
        CONVERT(NVARCHAR(2000), DECRYPTBYKEY(N.NotaTecnica)) AS NotaTecnica
    FROM Ordenes O
    INNER JOIN Intervenciones I ON O.IdOrden = I.IdOrden
    INNER JOIN IntervencionesNotas N ON I.IdIntervencion = N.IdIntervencion
    WHERE O.IdOrden = @IdOrden AND O.IdTecnico = @IdTecnico;

    CLOSE SYMMETRIC KEY ClaveDatos;
END

CREATE PROCEDURE sp_ListarOrdenes
AS
BEGIN
    SELECT O.IdOrden, O.Folio, E.Codigo AS Equipo, A.Nombre AS Area,
        T.Nombre AS Tecnico, O.Estado, O.Apertura, O.Cierre,
        CASE WHEN O.Prioridad = 1 THEN 'Alta'
             WHEN O.Prioridad = 2 THEN 'Media'
             ELSE 'Baja' END AS Prioridad,
        O.DescripcionFalla
    FROM Ordenes O
    INNER JOIN Equipos E ON O.IdEquipo = E.IdEquipo
    INNER JOIN Areas A ON E.IdArea = A.IdArea
    LEFT JOIN Tecnicos T ON O.IdTecnico = T.IdTecnico
    ORDER BY O.Prioridad, O.Apertura;
END

CREATE PROCEDURE sp_OrdenesDeTecnico
    @IdTecnico INT
AS
BEGIN
    SELECT O.IdOrden, O.Folio, E.Codigo AS Equipo, O.Estado, O.Apertura,
        CASE WHEN O.Prioridad = 1 THEN 'Alta'
             WHEN O.Prioridad = 2 THEN 'Media'
             ELSE 'Baja' END AS Prioridad,
        O.DescripcionFalla
    FROM Ordenes O
    INNER JOIN Equipos E ON O.IdEquipo = E.IdEquipo
    WHERE O.IdTecnico = @IdTecnico
    ORDER BY O.Prioridad, O.Apertura;
END

CREATE PROCEDURE sp_HistorialEquipo
    @IdEquipo INT
AS
BEGIN
    SELECT E.Codigo, A.Nombre AS Area,
        O.Folio, O.Apertura, O.Cierre, O.Estado, O.DescripcionFalla
    FROM Equipos E
    INNER JOIN Areas A ON E.IdArea = A.IdArea
    INNER JOIN Ordenes O ON E.IdEquipo = O.IdEquipo
    WHERE E.IdEquipo = @IdEquipo
    ORDER BY O.Apertura DESC;
END

CREATE PROCEDURE sp_ReporteFallasPorArea
AS
BEGIN
    SELECT A.Nombre AS Area,
        COUNT(O.IdOrden) AS TotalFallas,
        SUM(CASE WHEN O.Estado <> 'Cerrada' THEN 1 ELSE 0 END) AS FallasPendientes
    FROM Areas A
    LEFT JOIN Equipos E ON A.IdArea = E.IdArea
    LEFT JOIN Ordenes O ON E.IdEquipo = O.IdEquipo
    GROUP BY A.Nombre
    ORDER BY TotalFallas DESC;
END

CREATE PROCEDURE sp_RankingFallasEquipos
    @MinimoFallas INT = 2
AS
BEGIN
    SELECT DENSE_RANK() OVER (ORDER BY COUNT(O.IdOrden) DESC) AS Posicion,
        E.Codigo, A.Nombre AS Area, COUNT(O.IdOrden) AS Fallas
    FROM Equipos E
    INNER JOIN Areas A ON E.IdArea = A.IdArea
    INNER JOIN Ordenes O ON E.IdEquipo = O.IdEquipo
    GROUP BY E.Codigo, A.Nombre
    HAVING COUNT(O.IdOrden) >= @MinimoFallas
    ORDER BY Posicion;
END

CREATE PROCEDURE sp_CierresPorAreaMes
    @Anio INT
AS
BEGIN
    SELECT Area, [1] AS Enero, [2] AS Febrero, [3] AS Marzo
    FROM (
        SELECT A.Nombre AS Area, MONTH(O.Cierre) AS Mes, O.IdOrden
        FROM Ordenes O
        INNER JOIN Equipos E ON O.IdEquipo = E.IdEquipo
        INNER JOIN Areas A ON E.IdArea = A.IdArea
        WHERE O.Estado = 'Cerrada' AND YEAR(O.Cierre) = @Anio
    ) AS Fuente
    PIVOT (COUNT(IdOrden) FOR Mes IN ([1], [2], [3])) AS PivotCierres;
END

-- ROLES Y PERMISOS
CREATE ROLE rol_administrador;
CREATE ROLE rol_supervisor;
CREATE ROLE rol_tecnico;

GRANT SELECT, INSERT, UPDATE, DELETE ON Areas     TO rol_administrador;
GRANT SELECT, INSERT, UPDATE, DELETE ON Equipos   TO rol_administrador;
GRANT SELECT, INSERT, UPDATE, DELETE ON Tecnicos  TO rol_administrador;
GRANT SELECT, INSERT, UPDATE, DELETE ON Repuestos TO rol_administrador;
GRANT SELECT, INSERT, UPDATE, DELETE ON Usuarios  TO rol_administrador;

GRANT SELECT ON Areas    TO rol_supervisor;
GRANT SELECT ON Equipos  TO rol_supervisor;
GRANT SELECT ON Tecnicos TO rol_supervisor;
GRANT EXECUTE ON sp_AbrirOrden               TO rol_supervisor;
GRANT EXECUTE ON sp_AsignarTecnico           TO rol_supervisor;
GRANT EXECUTE ON sp_ListarOrdenes            TO rol_supervisor;
GRANT EXECUTE ON sp_ConsultarNotasSupervisor TO rol_supervisor;
GRANT EXECUTE ON sp_HistorialEquipo          TO rol_supervisor;
GRANT EXECUTE ON sp_ReporteFallasPorArea     TO rol_supervisor;
GRANT EXECUTE ON sp_RankingFallasEquipos     TO rol_supervisor;
GRANT EXECUTE ON sp_CierresPorAreaMes        TO rol_supervisor;

GRANT SELECT ON Repuestos TO rol_tecnico;
GRANT EXECUTE ON sp_OrdenesDeTecnico             TO rol_tecnico;
GRANT EXECUTE ON sp_RegistrarIntervencionYCerrar TO rol_tecnico;
GRANT EXECUTE ON sp_CerrarOrden                  TO rol_tecnico;
GRANT EXECUTE ON sp_ConsultarNotasTecnico        TO rol_tecnico;

REVOKE SELECT ON IntervencionesNotas FROM rol_administrador;
REVOKE SELECT ON IntervencionesNotas FROM rol_tecnico;
REVOKE SELECT ON IntervencionesNotas FROM rol_supervisor;
REVOKE SELECT, UPDATE, DELETE ON Ordenes FROM rol_tecnico;

CREATE USER u_admin WITHOUT LOGIN;
CREATE USER u_supervisor WITHOUT LOGIN;
CREATE USER u_tecnico WITHOUT LOGIN;
CREATE USER u_sinpermiso WITHOUT LOGIN;

ALTER ROLE rol_administrador ADD MEMBER u_admin;
ALTER ROLE rol_supervisor ADD MEMBER u_supervisor;
ALTER ROLE rol_tecnico ADD MEMBER u_tecnico;

-- VERIFICACIÓN
SELECT * FROM Areas;
SELECT * FROM Equipos;
EXEC sp_ListarOrdenes;
EXEC sp_ConsultarNotasSupervisor @IdOrden = 5;

-- VER SI SE GUARDO EN LA BASE DE DATOS
USE MantenimientoIndustrial
SELECT * FROM Tecnicos;
SELECT * FROM Ordenes ORDER BY IdOrden DESC;
SELECT * FROM AuditoriaOrdenes ORDER BY IdAuditoria DESC;
SELECT * FROM IntervencionesNotas;  
SELECT * FROM Errores;

SELECT u.username, g.name AS rol
FROM auth_user u
LEFT JOIN auth_user_groups ug ON u.id = ug.user_id
LEFT JOIN auth_group g ON ug.group_id = g.id;