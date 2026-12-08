import re
from datetime import date
from functools import wraps

from django.contrib import messages
from django.contrib.auth.decorators import login_required
from django.contrib.auth.models import Group, User
from django.core.exceptions import PermissionDenied
from django.db import DatabaseError, connection, transaction
from django.shortcuts import get_object_or_404, redirect, render

from .models import Area, Equipo, Orden, Perfil, Repuesto, Tecnico

ROLES = ['Administrador', 'Supervisor', 'Tecnico']


# =====================================================================
#  HERRAMIENTAS
# =====================================================================

def ejecutar_sp(sql, params=None):
    """Ejecuta un procedimiento almacenado y regresa sus filas como diccionarios."""
    with connection.cursor() as cursor:
        cursor.execute('SET NOCOUNT ON; ' + sql, params or [])
        while True:
            if cursor.description:
                columnas = [col[0] for col in cursor.description]
                return [dict(zip(columnas, fila)) for fila in cursor.fetchall()]
            if not cursor.nextset():
                return []


def mensaje_error(error):
    """Convierte el error de SQL Server en un mensaje legible (ej. el texto de tus THROW)."""
    texto = str(error)
    if '[SQL Server]' in texto:
        texto = texto.split('[SQL Server]')[-1]
        texto = re.split(r'\s*\(\d+\)\s*\(SQL', texto)[0]
    return texto.strip(" '\")")


def rol_de(user):
    if user.is_superuser or user.groups.filter(name='Administrador').exists():
        return 'Administrador'
    if user.groups.filter(name='Supervisor').exists():
        return 'Supervisor'
    if user.groups.filter(name='Tecnico').exists():
        return 'Tecnico'
    return None


def rol_requerido(*roles):
    """Decorador: solo deja pasar a usuarios con alguno de los roles indicados."""
    def decorador(vista):
        @login_required
        @wraps(vista)
        def envoltura(request, *args, **kwargs):
            rol = rol_de(request.user)
            if rol not in roles:
                raise PermissionDenied
            request.rol = rol
            return vista(request, *args, **kwargs)
        return envoltura
    return decorador


def a_entero(valor):
    try:
        return int(valor)
    except (TypeError, ValueError):
        return None


@login_required
def inicio(request):
    destino = {
        'Administrador': 'admin_inicio',
        'Supervisor': 'sup_inicio',
        'Tecnico': 'tec_inicio',
    }.get(rol_de(request.user))
    if not destino:
        raise PermissionDenied('Tu usuario no tiene un rol asignado.')
    return redirect(destino)


# =====================================================================
#  ADMINISTRADOR
# =====================================================================

@rol_requerido('Administrador')
def admin_inicio(request):
    contexto = {
        'total_usuarios': User.objects.count(),
        'tecnicos_activos': Tecnico.objects.filter(activo=True).count(),
        'total_equipos': Equipo.objects.count(),
        'equipos_mant': Equipo.objects.filter(estado='En mantenimiento').count(),
        'repuestos_bajos': Repuesto.objects.filter(existencia__lt=5).order_by('existencia'),
        'usuarios_recientes': User.objects.order_by('-date_joined')[:5],
    }
    for u in contexto['usuarios_recientes']:
        u.rol = rol_de(u) or 'Sin rol'
    return render(request, 'administrador/inicio.html', contexto)


@rol_requerido('Administrador')
def admin_usuarios(request):
    if request.method == 'POST':
        accion = request.POST.get('accion')

        if accion == 'crear':
            username = request.POST.get('username', '').strip()
            password = request.POST.get('password', '')
            rol = request.POST.get('rol')
            id_tecnico = a_entero(request.POST.get('tecnico'))

            if not username or len(password) < 6:
                messages.error(request, 'Escribe un usuario y una contraseña de al menos 6 caracteres.')
            elif User.objects.filter(username=username).exists():
                messages.error(request, f'El usuario "{username}" ya existe.')
            elif rol not in ROLES:
                messages.error(request, 'Elige un rol válido.')
            elif rol == 'Tecnico' and not id_tecnico:
                messages.error(request, 'Un usuario técnico debe ligarse a un técnico.')
            else:
                with transaction.atomic():
                    usuario = User.objects.create_user(
                        username=username,
                        password=password,
                        first_name=request.POST.get('first_name', '').strip(),
                        last_name=request.POST.get('last_name', '').strip(),
                        email=request.POST.get('email', '').strip(),
                        is_staff=(rol == 'Administrador'),
                    )
                    grupo, _ = Group.objects.get_or_create(name=rol)
                    usuario.groups.add(grupo)
                    if rol == 'Tecnico':
                        Perfil.objects.create(usuario=usuario, tecnico_id=id_tecnico)
                messages.success(request, f'Usuario "{username}" creado como {rol}.')

        elif accion == 'estado':
            usuario = get_object_or_404(User, pk=a_entero(request.POST.get('id')))
            if usuario == request.user:
                messages.error(request, 'No puedes desactivar tu propia cuenta.')
            else:
                usuario.is_active = not usuario.is_active
                usuario.save(update_fields=['is_active'])
                estado = 'activado' if usuario.is_active else 'desactivado'
                messages.success(request, f'Usuario "{usuario.username}" {estado}.')

        return redirect('admin_usuarios')

    usuarios = list(User.objects.select_related('perfil__tecnico').order_by('username'))
    for u in usuarios:
        u.rol = rol_de(u) or 'Sin rol'
        perfil = getattr(u, 'perfil', None)
        u.tecnico_ligado = perfil.tecnico if perfil and perfil.tecnico_id else None

    ligados = Perfil.objects.exclude(tecnico=None).values_list('tecnico_id', flat=True)
    tecnicos_libres = Tecnico.objects.filter(activo=True).exclude(id_tecnico__in=list(ligados))

    return render(request, 'administrador/usuarios.html', {
        'usuarios': usuarios,
        'roles': ROLES,
        'tecnicos_libres': tecnicos_libres,
    })


@rol_requerido('Administrador')
def admin_tecnicos(request):
    if request.method == 'POST':
        accion = request.POST.get('accion')

        if accion == 'crear':
            nombre = request.POST.get('nombre', '').strip()
            correo = request.POST.get('correo', '').strip()
            if not nombre or not correo:
                messages.error(request, 'Escribe el nombre y el correo del técnico.')
            else:
                Tecnico.objects.create(nombre=nombre, correo=correo, activo=True)
                messages.success(request, f'Técnico "{nombre}" registrado.')

        elif accion == 'estado':
            tecnico = get_object_or_404(Tecnico, pk=a_entero(request.POST.get('id')))
            Tecnico.objects.filter(pk=tecnico.pk).update(activo=not tecnico.activo)
            estado = 'desactivado' if tecnico.activo else 'activado'
            messages.success(request, f'Técnico "{tecnico.nombre}" {estado}.')

        return redirect('admin_tecnicos')

    tecnicos = Tecnico.objects.order_by('-activo', 'nombre')
    return render(request, 'administrador/tecnicos.html', {'tecnicos': tecnicos})


@rol_requerido('Administrador')
def admin_equipos(request):
    if request.method == 'POST':
        codigo = request.POST.get('codigo', '').strip().upper()
        id_area = a_entero(request.POST.get('area'))
        if not codigo or not id_area:
            messages.error(request, 'Escribe el código y elige el área.')
        elif Equipo.objects.filter(codigo=codigo).exists():
            messages.error(request, f'Ya existe un equipo con el código {codigo}.')
        else:
            Equipo.objects.create(codigo=codigo, area_id=id_area, estado='Operativo')
            messages.success(request, f'Equipo {codigo} registrado.')
        return redirect('admin_equipos')

    return render(request, 'administrador/equipos.html', {
        'equipos': Equipo.objects.select_related('area').order_by('area__nombre', 'codigo'),
        'areas': Area.objects.order_by('nombre'),
    })


@rol_requerido('Administrador')
def admin_repuestos(request):
    if request.method == 'POST':
        accion = request.POST.get('accion')
        try:
            # Repuestos tiene triggers de auditoría, por eso se usa SQL directo
            with connection.cursor() as cursor:
                if accion == 'crear':
                    sku = request.POST.get('sku', '').strip().upper()
                    descripcion = request.POST.get('descripcion', '').strip()
                    existencia = a_entero(request.POST.get('existencia'))
                    if not sku or not descripcion or existencia is None or existencia < 0:
                        messages.error(request, 'Completa SKU, descripción y una existencia válida.')
                    else:
                        cursor.execute(
                            'INSERT INTO Repuestos (SKU, Descripcion, Existencia) VALUES (%s, %s, %s)',
                            [sku, descripcion, existencia])
                        messages.success(request, f'Repuesto {sku} registrado.')

                elif accion == 'reabastecer':
                    id_repuesto = a_entero(request.POST.get('id'))
                    cantidad = a_entero(request.POST.get('cantidad'))
                    if not cantidad or cantidad <= 0:
                        messages.error(request, 'La cantidad a agregar debe ser mayor a 0.')
                    else:
                        cursor.execute(
                            'UPDATE Repuestos SET Existencia = Existencia + %s WHERE IdRepuesto = %s',
                            [cantidad, id_repuesto])
                        messages.success(request, f'Se agregaron {cantidad} piezas al inventario.')
        except DatabaseError as e:
            messages.error(request, mensaje_error(e))
        return redirect('admin_repuestos')

    return render(request, 'administrador/repuestos.html', {
        'repuestos': Repuesto.objects.order_by('sku'),
    })


# =====================================================================
#  SUPERVISOR
# =====================================================================

def _volver(request, por_defecto):
    destino = request.POST.get('volver')
    return redirect(destino if destino in ('sup_inicio', 'sup_ordenes') else por_defecto)


@rol_requerido('Supervisor')
def sup_inicio(request):
    ordenes = ejecutar_sp('EXEC sp_ListarOrdenes')
    return render(request, 'supervisor/inicio.html', {
        'abiertas': sum(1 for o in ordenes if o['Estado'] == 'Abierta'),
        'asignadas': sum(1 for o in ordenes if o['Estado'] == 'Asignada'),
        'cerradas': sum(1 for o in ordenes if o['Estado'] == 'Cerrada'),
        'equipos_mant': Equipo.objects.filter(estado='En mantenimiento').count(),
        'pendientes': [o for o in ordenes if o['Estado'] == 'Abierta'],
        'en_proceso': [o for o in ordenes if o['Estado'] == 'Asignada'],
        'tecnicos': Tecnico.objects.filter(activo=True).order_by('nombre'),
    })


@rol_requerido('Supervisor')
def sup_ordenes(request):
    ordenes = ejecutar_sp('EXEC sp_ListarOrdenes')
    filtro = request.GET.get('estado', '')
    if filtro in ('Abierta', 'Asignada', 'Cerrada'):
        ordenes = [o for o in ordenes if o['Estado'] == filtro]
    return render(request, 'supervisor/ordenes.html', {
        'ordenes': ordenes,
        'filtro': filtro,
        'tecnicos': Tecnico.objects.filter(activo=True).order_by('nombre'),
    })


@rol_requerido('Supervisor')
def sup_nueva_orden(request):
    if request.method == 'POST':
        id_equipo = a_entero(request.POST.get('equipo'))
        prioridad = a_entero(request.POST.get('prioridad'))
        descripcion = request.POST.get('descripcion', '').strip()
        if not id_equipo or prioridad not in (1, 2, 3) or not descripcion:
            messages.error(request, 'Elige el equipo, la prioridad y describe la falla.')
        else:
            try:
                resultado = ejecutar_sp(
                    'EXEC sp_AbrirOrden @IdEquipo = %s, @Prioridad = %s, @DescripcionFalla = %s',
                    [id_equipo, prioridad, descripcion[:250]])
                folio = resultado[0]['Folio'] if resultado else ''
                messages.success(request, f'Orden con folio {folio} abierta. Ya puedes asignarle un técnico.')
                return redirect('sup_inicio')
            except DatabaseError as e:
                messages.error(request, mensaje_error(e))

    return render(request, 'supervisor/nueva_orden.html', {
        'equipos': Equipo.objects.select_related('area').order_by('area__nombre', 'codigo'),
    })


@rol_requerido('Supervisor')
def sup_asignar(request):
    if request.method != 'POST':
        return redirect('sup_ordenes')
    id_orden = a_entero(request.POST.get('orden'))
    id_tecnico = a_entero(request.POST.get('tecnico'))
    if not id_orden or not id_tecnico:
        messages.error(request, 'Elige un técnico para asignar la orden.')
    else:
        try:
            ejecutar_sp('EXEC sp_AsignarTecnico @IdOrden = %s, @IdTecnico = %s', [id_orden, id_tecnico])
            messages.success(request, 'Técnico asignado correctamente.')
        except DatabaseError as e:
            messages.error(request, mensaje_error(e))
    return _volver(request, 'sup_ordenes')


@rol_requerido('Supervisor')
def sup_notas(request, id_orden):
    orden = get_object_or_404(Orden.objects.select_related('equipo__area', 'tecnico'), pk=id_orden)
    notas = ejecutar_sp('EXEC sp_ConsultarNotasSupervisor @IdOrden = %s', [id_orden])
    return render(request, 'supervisor/notas.html', {'orden': orden, 'notas': notas})


@rol_requerido('Supervisor')
def sup_equipos(request):
    return render(request, 'supervisor/equipos.html', {
        'equipos': Equipo.objects.select_related('area').order_by('area__nombre', 'codigo'),
    })


@rol_requerido('Supervisor')
def sup_historial(request, id_equipo):
    equipo = get_object_or_404(Equipo.objects.select_related('area'), pk=id_equipo)
    historial = ejecutar_sp('EXEC sp_HistorialEquipo @IdEquipo = %s', [id_equipo])
    return render(request, 'supervisor/historial.html', {'equipo': equipo, 'historial': historial})


@rol_requerido('Supervisor')
def sup_reportes(request):
    anio = a_entero(request.GET.get('anio')) or date.today().year

    por_area = ejecutar_sp('EXEC sp_ReporteFallasPorArea')
    maximo = max([r['TotalFallas'] for r in por_area] + [1])
    for r in por_area:
        r['porcentaje'] = round(r['TotalFallas'] * 100 / maximo)

    return render(request, 'supervisor/reportes.html', {
        'por_area': por_area,
        'ranking': ejecutar_sp('EXEC sp_RankingFallasEquipos @MinimoFallas = %s', [2]),
        'cierres': ejecutar_sp('EXEC sp_CierresPorAreaMes @Anio = %s', [anio]),
        'anio': anio,
    })


# =====================================================================
#  TÉCNICO
# =====================================================================

def _tecnico_actual(request):
    perfil = getattr(request.user, 'perfil', None)
    if not perfil or not perfil.tecnico_id:
        raise PermissionDenied('Tu cuenta no está ligada a ningún técnico.')
    return perfil.tecnico


@rol_requerido('Tecnico')
def tec_inicio(request):
    tecnico = _tecnico_actual(request)
    ordenes = ejecutar_sp('EXEC sp_OrdenesDeTecnico @IdTecnico = %s', [tecnico.id_tecnico])
    asignadas = [o for o in ordenes if o['Estado'] == 'Asignada']
    return render(request, 'tecnico/inicio.html', {
        'tecnico': tecnico,
        'asignadas': asignadas,
        'total_asignadas': len(asignadas),
        'total_cerradas': sum(1 for o in ordenes if o['Estado'] == 'Cerrada'),
        'alta': sum(1 for o in asignadas if o['Prioridad'] == 'Alta'),
    })


@rol_requerido('Tecnico')
def tec_intervencion(request, id_orden):
    tecnico = _tecnico_actual(request)
    orden = Orden.objects.select_related('equipo__area').filter(
        pk=id_orden, tecnico_id=tecnico.id_tecnico, estado='Asignada').first()
    if not orden:
        messages.error(request, 'Esa orden no está asignada a ti o ya fue cerrada.')
        return redirect('tec_inicio')

    if request.method == 'POST':
        diagnostico = request.POST.get('diagnostico', '').strip()
        nota = request.POST.get('nota', '').strip()
        id_repuesto = a_entero(request.POST.get('repuesto'))
        cantidad = a_entero(request.POST.get('cantidad')) if id_repuesto else None

        if not diagnostico or not nota:
            messages.error(request, 'Escribe el diagnóstico y la nota técnica.')
        elif id_repuesto and not cantidad:
            messages.error(request, 'Indica cuántas piezas usaste del repuesto.')
        else:
            try:
                ejecutar_sp(
                    'EXEC sp_RegistrarIntervencionYCerrar @IdOrden = %s, @IdTecnico = %s, '
                    '@Diagnostico = %s, @NotaTecnica = %s, @IdRepuesto = %s, @Cantidad = %s',
                    [orden.id_orden, tecnico.id_tecnico, diagnostico, nota, id_repuesto, cantidad])
                messages.success(request, f'Orden {orden.folio} cerrada. ¡Buen trabajo!')
                return redirect('tec_inicio')
            except DatabaseError as e:
                messages.error(request, mensaje_error(e))

    return render(request, 'tecnico/intervencion.html', {
        'orden': orden,
        'repuestos': Repuesto.objects.filter(existencia__gt=0).order_by('descripcion'),
    })


@rol_requerido('Tecnico')
def tec_historial(request):
    tecnico = _tecnico_actual(request)
    ordenes = ejecutar_sp('EXEC sp_OrdenesDeTecnico @IdTecnico = %s', [tecnico.id_tecnico])
    return render(request, 'tecnico/historial.html', {
        'cerradas': [o for o in ordenes if o['Estado'] == 'Cerrada'],
    })


@rol_requerido('Tecnico')
def tec_notas(request, id_orden):
    tecnico = _tecnico_actual(request)
    orden = get_object_or_404(Orden.objects.select_related('equipo'),
                              pk=id_orden, tecnico_id=tecnico.id_tecnico)
    notas = ejecutar_sp('EXEC sp_ConsultarNotasTecnico @IdOrden = %s, @IdTecnico = %s',
                        [id_orden, tecnico.id_tecnico])
    return render(request, 'tecnico/notas.html', {'orden': orden, 'notas': notas})


@rol_requerido('Tecnico')
def tec_repuestos(request):
    return render(request, 'tecnico/repuestos.html', {
        'repuestos': Repuesto.objects.order_by('descripcion'),
    })
