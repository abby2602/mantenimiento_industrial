from django.db import models
from django.contrib.auth.models import User


# ===== Tus tablas (ya existen en SQL Server; managed=False = Django no las toca) =====

class Area(models.Model):
    id_area = models.AutoField(primary_key=True, db_column='IdArea')
    nombre = models.CharField(max_length=80, unique=True, db_column='Nombre')

    class Meta:
        managed = False
        db_table = 'Areas'

    def __str__(self):
        return self.nombre


class Equipo(models.Model):
    id_equipo = models.AutoField(primary_key=True, db_column='IdEquipo')
    area = models.ForeignKey(Area, on_delete=models.DO_NOTHING, db_column='IdArea')
    codigo = models.CharField(max_length=20, unique=True, db_column='Codigo')
    estado = models.CharField(max_length=20, db_column='Estado')

    class Meta:
        managed = False
        db_table = 'Equipos'

    def __str__(self):
        return self.codigo


class Tecnico(models.Model):
    id_tecnico = models.AutoField(primary_key=True, db_column='IdTecnico')
    nombre = models.CharField(max_length=100, db_column='Nombre')
    correo = models.CharField(max_length=150, db_column='Correo')
    activo = models.BooleanField(default=True, db_column='Activo')

    class Meta:
        managed = False
        db_table = 'Tecnicos'

    def __str__(self):
        return self.nombre


class Orden(models.Model):
    id_orden = models.AutoField(primary_key=True, db_column='IdOrden')
    folio = models.BigIntegerField(unique=True, db_column='Folio')
    equipo = models.ForeignKey(Equipo, on_delete=models.DO_NOTHING, db_column='IdEquipo')
    tecnico = models.ForeignKey(Tecnico, on_delete=models.DO_NOTHING, db_column='IdTecnico',
                                null=True, blank=True)
    apertura = models.DateTimeField(db_column='Apertura')
    cierre = models.DateTimeField(null=True, blank=True, db_column='Cierre')
    estado = models.CharField(max_length=20, db_column='Estado')
    prioridad = models.SmallIntegerField(db_column='Prioridad')
    descripcion_falla = models.CharField(max_length=250, db_column='DescripcionFalla')

    class Meta:
        managed = False
        db_table = 'Ordenes'

    def __str__(self):
        return f'Folio {self.folio}'


class Repuesto(models.Model):
    id_repuesto = models.AutoField(primary_key=True, db_column='IdRepuesto')
    sku = models.CharField(max_length=30, unique=True, db_column='SKU')
    descripcion = models.CharField(max_length=100, db_column='Descripcion')
    existencia = models.IntegerField(db_column='Existencia')

    class Meta:
        managed = False
        db_table = 'Repuestos'

    def __str__(self):
        return f'{self.sku} - {self.descripcion}'


# ===== Tabla nueva de Django: liga cada cuenta con un técnico =====

class Perfil(models.Model):
    usuario = models.OneToOneField(User, on_delete=models.CASCADE)
    tecnico = models.ForeignKey(Tecnico, on_delete=models.DO_NOTHING, null=True, blank=True,
                                db_constraint=False)

    def __str__(self):
        return self.usuario.username