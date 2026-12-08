"""
URL configuration for mantenimiento project.

The `urlpatterns` list routes URLs to views. For more information please see:
    https://docs.djangoproject.com/en/6.1/topics/http/urls/
Examples:
Function views
    1. Add an import:  from my_app import views
    2. Add a URL to urlpatterns:  path('', views.home, name='home')
Class-based views
    1. Add an import:  from other_app.views import Home
    2. Add a URL to urlpatterns:  path('', Home.as_view(), name='home')
Including another URLconf
    1. Import the include() function: from django.urls import include, path
    2. Add a URL to urlpatterns:  path('blog/', include('blog.urls'))
"""
from django.contrib import admin
from django.contrib.auth import views as auth_views
from django.urls import path
from core import views

urlpatterns = [
    path('admin/', admin.site.urls),
    path('login/', auth_views.LoginView.as_view(template_name='login.html',
                                                redirect_authenticated_user=True), name='login'),
    path('logout/', auth_views.LogoutView.as_view(), name='logout'),
    path('', views.inicio, name='inicio'),

    # Administrador
    path('administrador/', views.admin_inicio, name='admin_inicio'),
    path('administrador/usuarios/', views.admin_usuarios, name='admin_usuarios'),
    path('administrador/tecnicos/', views.admin_tecnicos, name='admin_tecnicos'),
    path('administrador/equipos/', views.admin_equipos, name='admin_equipos'),
    path('administrador/repuestos/', views.admin_repuestos, name='admin_repuestos'),

    # Supervisor
    path('supervisor/', views.sup_inicio, name='sup_inicio'),
    path('supervisor/ordenes/', views.sup_ordenes, name='sup_ordenes'),
    path('supervisor/ordenes/nueva/', views.sup_nueva_orden, name='sup_nueva_orden'),
    path('supervisor/ordenes/asignar/', views.sup_asignar, name='sup_asignar'),
    path('supervisor/ordenes/<int:id_orden>/notas/', views.sup_notas, name='sup_notas'),
    path('supervisor/equipos/', views.sup_equipos, name='sup_equipos'),
    path('supervisor/equipos/<int:id_equipo>/', views.sup_historial, name='sup_historial'),
    path('supervisor/reportes/', views.sup_reportes, name='sup_reportes'),

    # Técnico
    path('tecnico/', views.tec_inicio, name='tec_inicio'),
    path('tecnico/ordenes/<int:id_orden>/cerrar/', views.tec_intervencion, name='tec_intervencion'),
    path('tecnico/ordenes/<int:id_orden>/notas/', views.tec_notas, name='tec_notas'),
    path('tecnico/historial/', views.tec_historial, name='tec_historial'),
    path('tecnico/repuestos/', views.tec_repuestos, name='tec_repuestos'),
]