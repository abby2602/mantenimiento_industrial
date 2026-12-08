from django.contrib import admin
from .models import Area, Equipo, Tecnico, Orden, Repuesto, Perfil

admin.site.register([Area, Equipo, Tecnico, Orden, Repuesto, Perfil])