import 'catalog.dart';

final publicDirectory = <Service>[
  Service({
    'title': 'Mantenimiento y reparación de computadoras',
    'description':
        'Asistencia técnica para equipos de escritorio y portátiles.',
    'features':
        'Ensamblado de equipos\nMantenimiento\nReparación y asesoramiento',
    'service_area': 'Av. D’Orbigny 2078, esquina Melchor Pérez, Cochabamba',
    'availability': 'Lun–vie 9:30–12:30 y 14:30–18:00 · sáb 9:30–12:30',
    'profiles': {'full_name': 'Nilenium'},
    'categories': {'name': 'Soporte informático'},
    'directory_url': 'https://nilenium.net/services/itsupport/',
  }),
  Service({
    'title': 'Servicio técnico de laptops y PC',
    'description': 'Reparación de computadoras y atención en tienda física.',
    'features': 'Reparación de laptops\nReparación de PC',
    'service_area':
        'Esteban Arce 1511, local 03, entre Quillacollo y Tapacarí, Cochabamba',
    'availability': 'Horario de tienda · lun–vie 10:00–19:30',
    'profiles': {'full_name': 'SpartanTech'},
    'categories': {'name': 'Soporte informático'},
    'directory_url': 'https://spartantech.store/?page_id=941',
  }),
  Service({
    'title': 'Mesa de ayuda y soporte técnico empresarial',
    'description': 'Atención técnica presencial y remota para empresas de Cochabamba y Quillacollo.',
    'features': 'Asistencia remota\nVisitas técnicas programadas\nSeguimiento de incidencias',
    'service_area': 'Mallco Chapi, Quillacollo, Cochabamba',
    'availability': 'Lun–vie 8:30–18:30 · emergencias con póliza activa',
    'profiles': {'full_name': 'SoporteBo'},
    'categories': {'name': 'Soporte informático'},
    'directory_url': 'https://www.sboti.net/#contacto',
  }),
];
