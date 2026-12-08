# Sistema de Mantenimiento Industrial

Aplicación web en Django + SQL Server para gestionar órdenes de mantenimiento
con tres roles: Administrador, Supervisor y Técnico.

**Autores:** Sánchez Díaz Guadalupe Abigail y Suarez Lozada Kassandra — UNITEC Campus Sur

## Tecnologías
- Python 3.14 / Django 6
- SQL Server (procedimientos almacenados, triggers, cifrado AES-256, roles)
- mssql-django + ODBC Driver 18

## Cómo ejecutarlo
1. Ejecutar `PROYECTONEW.sql` en SQL Server Management Studio.
2. Crear el entorno e instalar dependencias:
   ```
   python -m venv venv
   venv\Scripts\activate
   pip install django mssql-django
   ```
3. Ajustar `HOST` y `driver` en `mantenimiento/settings.py` según el equipo.
4. Ejecutar:
   ```
   python manage.py migrate
   python manage.py createsuperuser
   python manage.py runserver
   ```
5. Entrar a http://127.0.0.1:8000 (o dar doble clic a `iniciar.bat`).

## Roles
| Rol | Puede |
|---|---|
| Administrador | Gestionar usuarios, técnicos, equipos y repuestos |
| Supervisor | Abrir órdenes, asignar técnicos, ver notas y reportes |
| Técnico | Ver sus órdenes, registrar intervenciones y cerrarlas |
