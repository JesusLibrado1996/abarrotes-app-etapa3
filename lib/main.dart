import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const AbarrotesApp());
}

class AbarrotesApp extends StatelessWidget {
  const AbarrotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Abarrotes - Inventario y Pedidos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
      ),
      home: const PrincipalShell(),
    );
  }
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

class PrincipalShell extends StatefulWidget {
  const PrincipalShell({super.key});

  @override
  State<PrincipalShell> createState() => _PrincipalShellState();
}

class _PrincipalShellState extends State<PrincipalShell> {
  final CollectionReference productosRef =
      FirebaseFirestore.instance.collection('productos');
  final CollectionReference pedidosRef =
      FirebaseFirestore.instance.collection('pedidos');

  int _indicePantalla = 0;
  String? _productoSeleccionadoId;
  final Map<String, Map<String, dynamic>> _borradorPedido = {};

  void _irA(int indice, {String? productoId}) {
    setState(() {
      _indicePantalla = indice;
      if (productoId != null) {
        _productoSeleccionadoId = productoId;
      }
    });
  }

  void _agregarAlPedido(DocumentSnapshot doc, {int cantidadInicial = 1}) {
    final data = doc.data() as Map<String, dynamic>;
    final actual = _borradorPedido[doc.id];
    final nuevaCant = actual != null
        ? _toInt(actual['cantidad']) + cantidadInicial
        : cantidadInicial;

    setState(() {
      _borradorPedido[doc.id] = {
        'id': doc.id,
        'nombre': (data['nombre'] ?? 'Sin nombre').toString(),
        'unidad': (data['unidad'] ?? 'pieza').toString(),
        'cantidad': nuevaCant < 1 ? 1 : nuevaCant,
      };
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Agregado al pedido: ${data['nombre'] ?? 'Producto'}'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _ajustarStock(DocumentSnapshot doc, int delta) async {
    final data = doc.data() as Map<String, dynamic>;
    final actual = _toInt(data['existencia']);
    final nueva = actual + delta;
    if (nueva < 0) return;
    await productosRef.doc(doc.id).update({'existencia': nueva});
  }

  String _tituloAppBar() {
    switch (_indicePantalla) {
      case 1:
        return 'Alertas bajas de stock';
      case 2:
        return 'Levantamiento de pedidos';
      case 3:
        return 'Detalle y gestión de producto';
      default:
        return 'Inicio / Consulta de productos';
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalBorrador = _borradorPedido.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(_tituloAppBar()),
        actions: [
          IconButton(
            tooltip: 'Alertas de bajo stock',
            icon: const Icon(Icons.warning_amber_rounded),
            onPressed: () => _irA(1),
          ),
          IconButton(
            tooltip: 'Levantamiento de pedidos',
            icon: Badge(
              isLabelVisible: totalBorrador > 0,
              label: Text('$totalBorrador'),
              child: const Icon(Icons.shopping_cart_checkout),
            ),
            onPressed: () => _irA(2),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.green),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Abarrotes App',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Inventario y surtido diario',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2),
              title: const Text('Inicio / Consulta de productos'),
              selected: _indicePantalla == 0,
              onTap: () {
                Navigator.pop(context);
                _irA(0);
              },
            ),
            ListTile(
              leading: const Icon(Icons.warning_amber_rounded),
              title: const Text('Alertas bajas de stock'),
              selected: _indicePantalla == 1,
              onTap: () {
                Navigator.pop(context);
                _irA(1);
              },
            ),
            ListTile(
              leading: const Icon(Icons.shopping_cart_checkout),
              title: const Text('Levantamiento de pedidos'),
              trailing: totalBorrador > 0 ? Text('($totalBorrador)') : null,
              selected: _indicePantalla == 2,
              onTap: () {
                Navigator.pop(context);
                _irA(2);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('Detalle y gestión de producto'),
              selected: _indicePantalla == 3,
              onTap: () {
                Navigator.pop(context);
                _irA(3);
              },
            ),
          ],
        ),
      ),
      floatingActionButton: _indicePantalla == 0
          ? FloatingActionButton(
              tooltip: 'Nuevo producto',
              onPressed: () => _abrirDialogoProducto(
                context,
                productosRef: productosRef,
              ),
              child: const Icon(Icons.add),
            )
          : null,
      body: StreamBuilder<QuerySnapshot>(
        stream: productosRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          switch (_indicePantalla) {
            case 1:
              return AlertasStockView(
                docs: docs,
                borradorPedido: _borradorPedido,
                onAgregarPedido: (doc) => _agregarAlPedido(doc),
                onIrAPedidos: () => _irA(2),
              );
            case 2:
              return PedidosView(
                borradorPedido: _borradorPedido,
                pedidosRef: pedidosRef,
                onCambiarCantidad: (id, delta) {
                  final item = _borradorPedido[id];
                  if (item == null) return;
                  final nueva = _toInt(item['cantidad']) + delta;
                  setState(() {
                    if (nueva <= 0) {
                      _borradorPedido.remove(id);
                    } else {
                      item['cantidad'] = nueva;
                    }
                  });
                },
                onEstablecerCantidad: (id, cant) {
                  if (!_borradorPedido.containsKey(id)) return;
                  setState(() {
                    if (cant < 1) {
                      _borradorPedido.remove(id);
                    } else {
                      _borradorPedido[id]!['cantidad'] = cant;
                    }
                  });
                },
                onPedidoConfirmado: () {
                  setState(() => _borradorPedido.clear());
                  _irA(0);
                },
              );
            case 3:
              return DetalleProductoView(
                docs: docs,
                productoId: _productoSeleccionadoId,
                productosRef: productosRef,
                onSeleccionarProducto: (id) =>
                    setState(() => _productoSeleccionadoId = id),
                onAjustarStock: _ajustarStock,
                onAgregarPedido: (doc) => _agregarAlPedido(doc),
                onVolverInicio: () => _irA(0),
              );
            default:
              return ConsultaProductosView(
                docs: docs,
                productosRef: productosRef,
                onVerAlertas: () => _irA(1),
                onAbrirDetalle: (id) => _irA(3, productoId: id),
                onAgregarPedido: (doc) => _agregarAlPedido(doc),
              );
          }
        },
      ),
    );
  }
}

class ConsultaProductosView extends StatefulWidget {
  final List<QueryDocumentSnapshot> docs;
  final CollectionReference productosRef;
  final VoidCallback onVerAlertas;
  final ValueChanged<String> onAbrirDetalle;
  final ValueChanged<QueryDocumentSnapshot> onAgregarPedido;

  const ConsultaProductosView({
    super.key,
    required this.docs,
    required this.productosRef,
    required this.onVerAlertas,
    required this.onAbrirDetalle,
    required this.onAgregarPedido,
  });

  @override
  State<ConsultaProductosView> createState() => _ConsultaProductosViewState();
}

class _ConsultaProductosViewState extends State<ConsultaProductosView> {
  final TextEditingController _buscarCtrl = TextEditingController();
  String _busqueda = '';

  @override
  void dispose() {
    _buscarCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bajoStockDocs = widget.docs.where((d) {
      final m = d.data() as Map<String, dynamic>;
      return _toInt(m['existencia']) <= _toInt(m['stock_minimo']);
    }).toList();

    final filtrados = widget.docs.where((d) {
      if (_busqueda.isEmpty) return true;
      final m = d.data() as Map<String, dynamic>;
      final nombre = (m['nombre'] ?? '').toString().toLowerCase();
      final codigo = (m['codigo'] ?? '').toString().toLowerCase();
      return nombre.contains(_busqueda) || codigo.contains(_busqueda);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Card(
            child: ListTile(
              title: Text(
                'Productos en bajo stock: ${bajoStockDocs.length} / ${widget.docs.length}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('Toca un producto para ver detalle o gestión'),
              trailing: TextButton(
                onPressed: widget.onVerAlertas,
                child: const Text('Ver alertas'),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: TextField(
            controller: _buscarCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar por nombre o código...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _busqueda.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _buscarCtrl.clear();
                        setState(() => _busqueda = '');
                      },
                    )
                  : null,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _busqueda = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: filtrados.isEmpty
              ? const Center(child: Text('No hay productos registrados'))
              : ListView.separated(
                  itemCount: filtrados.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final doc = filtrados[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final nombre = (data['nombre'] ?? 'Sin nombre').toString();
                    final codigo = (data['codigo'] ?? '').toString();
                    final existencia = _toInt(data['existencia']);
                    final minimo = _toInt(data['stock_minimo']);
                    final unidad = (data['unidad'] ?? 'pieza').toString();
                    final bajoStock = existencia <= minimo;

                    return ListTile(
                      onTap: () => widget.onAbrirDetalle(doc.id),
                      title: Row(
                        children: [
                          Expanded(child: Text(nombre)),
                          if (bajoStock)
                            const Chip(
                              label: Text('Stock bajo'),
                              backgroundColor: Colors.redAccent,
                            ),
                        ],
                      ),
                      subtitle: Text(
                        '${codigo.isNotEmpty ? 'Cód: $codigo | ' : ''}Existencia: $existencia $unidad | Mínimo: $minimo',
                      ),
                      trailing: IconButton(
                        tooltip: 'Agregar al pedido',
                        icon: const Icon(Icons.add_shopping_cart),
                        onPressed: () => widget.onAgregarPedido(doc),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class AlertasStockView extends StatelessWidget {
  final List<QueryDocumentSnapshot> docs;
  final Map<String, Map<String, dynamic>> borradorPedido;
  final ValueChanged<QueryDocumentSnapshot> onAgregarPedido;
  final VoidCallback onIrAPedidos;

  const AlertasStockView({
    super.key,
    required this.docs,
    required this.borradorPedido,
    required this.onAgregarPedido,
    required this.onIrAPedidos,
  });

  @override
  Widget build(BuildContext context) {
    final alertas = docs.where((d) {
      final m = d.data() as Map<String, dynamic>;
      return _toInt(m['existencia']) <= _toInt(m['stock_minimo']);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Artículos por surtir: ${alertas.length}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              FilledButton.icon(
                onPressed: onIrAPedidos,
                icon: const Icon(Icons.shopping_cart),
                label: Text('Ir a pedido (${borradorPedido.length})'),
              ),
            ],
          ),
        ),
        Expanded(
          child: alertas.isEmpty
              ? const Center(child: Text('No hay productos con stock bajo'))
              : ListView.separated(
                  itemCount: alertas.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final doc = alertas[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final nombre = (data['nombre'] ?? 'Sin nombre').toString();
                    final existencia = _toInt(data['existencia']);
                    final minimo = _toInt(data['stock_minimo']);
                    final unidad = (data['unidad'] ?? 'pieza').toString();
                    final yaSeleccionado = borradorPedido.containsKey(doc.id);

                    return ListTile(
                      title: Text(nombre),
                      subtitle: Text(
                        'Actual: $existencia $unidad | Mínimo esperado: $minimo',
                      ),
                      trailing: FilledButton.tonalIcon(
                        onPressed: () => onAgregarPedido(doc),
                        icon: Icon(yaSeleccionado ? Icons.check : Icons.add),
                        label: Text(yaSeleccionado ? 'Sumar +1' : 'Pedir'),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class PedidosView extends StatefulWidget {
  final Map<String, Map<String, dynamic>> borradorPedido;
  final CollectionReference pedidosRef;
  final void Function(String id, int delta) onCambiarCantidad;
  final void Function(String id, int cant) onEstablecerCantidad;
  final VoidCallback onPedidoConfirmado;

  const PedidosView({
    super.key,
    required this.borradorPedido,
    required this.pedidosRef,
    required this.onCambiarCantidad,
    required this.onEstablecerCantidad,
    required this.onPedidoConfirmado,
  });

  @override
  State<PedidosView> createState() => _PedidosViewState();
}

class _PedidosViewState extends State<PedidosView> {
  final TextEditingController _proveedorCtrl = TextEditingController();
  bool _guardando = false;

  @override
  void dispose() {
    _proveedorCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmarPedido() async {
    if (widget.borradorPedido.isEmpty || _guardando) return;
    setState(() => _guardando = true);

    await widget.pedidosRef.add({
      'proveedor': _proveedorCtrl.text.trim().isEmpty
          ? 'Proveedor general'
          : _proveedorCtrl.text.trim(),
      'estado': 'Pendiente',
      'fecha': FieldValue.serverTimestamp(),
      'items': widget.borradorPedido.values.toList(),
    });

    if (!mounted) return;
    setState(() => _guardando = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pedido guardado en Firestore')),
    );
    widget.onPedidoConfirmado();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.borradorPedido.values.toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _proveedorCtrl,
            decoration: const InputDecoration(
              labelText: 'Proveedor (opcional)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(
                  child: Text('No hay productos seleccionados para pedido'),
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final id = item['id'].toString();
                    final nombre = item['nombre'].toString();
                    final unidad = item['unidad'].toString();
                    final cant = _toInt(item['cantidad'], fallback: 1);

                    return ListTile(
                      title: Text(nombre),
                      subtitle: Text('Unidad: $unidad'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove),
                            onPressed: () => widget.onCambiarCantidad(id, -1),
                          ),
                          SizedBox(
                            width: 54,
                            child: TextFormField(
                              key: ValueKey('$id-$cant'),
                              initialValue: '$cant',
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              onFieldSubmitted: (val) {
                                final parsed = int.tryParse(val.trim());
                                if (parsed != null) {
                                  widget.onEstablecerCantidad(id, parsed);
                                }
                              },
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add),
                            onPressed: () => widget.onCambiarCantidad(id, 1),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: items.isEmpty || _guardando ? null : _confirmarPedido,
              icon: const Icon(Icons.check_circle),
              label: Text(_guardando ? 'Guardando...' : 'Confirmar pedido'),
            ),
          ),
        ),
        const Divider(height: 1),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Pedidos confirmados',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        SizedBox(
          height: 150,
          child: StreamBuilder<QuerySnapshot>(
            stream: widget.pedidosRef
                .orderBy('fecha', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(child: Text('Sin pedidos confirmados'));
              }
              final pedidos = snapshot.data!.docs;
              return ListView.builder(
                itemCount: pedidos.length,
                itemBuilder: (context, index) {
                  final p = pedidos[index].data() as Map<String, dynamic>;
                  final prov = (p['proveedor'] ?? 'Proveedor').toString();
                  final estado = (p['estado'] ?? 'Pendiente').toString();
                  final listaItems = (p['items'] as List<dynamic>? ?? []);
                  return ListTile(
                    dense: true,
                    title: Text('$prov ($estado)'),
                    subtitle: Text('${listaItems.length} producto(s)'),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class DetalleProductoView extends StatelessWidget {
  final List<QueryDocumentSnapshot> docs;
  final String? productoId;
  final CollectionReference productosRef;
  final ValueChanged<String> onSeleccionarProducto;
  final Future<void> Function(QueryDocumentSnapshot doc, int delta) onAjustarStock;
  final ValueChanged<QueryDocumentSnapshot> onAgregarPedido;
  final VoidCallback onVolverInicio;

  const DetalleProductoView({
    super.key,
    required this.docs,
    required this.productoId,
    required this.productosRef,
    required this.onSeleccionarProducto,
    required this.onAjustarStock,
    required this.onAgregarPedido,
    required this.onVolverInicio,
  });

  @override
  Widget build(BuildContext context) {
    if (docs.isEmpty) {
      return const Center(child: Text('No hay productos para gestionar'));
    }

    QueryDocumentSnapshot actualDoc = docs.first;
    for (final d in docs) {
      if (d.id == productoId) {
        actualDoc = d;
        break;
      }
    }

    final data = actualDoc.data() as Map<String, dynamic>;
    final nombre = (data['nombre'] ?? 'Sin nombre').toString();
    final codigo = (data['codigo'] ?? 'N/A').toString();
    final categoria = (data['categoria'] ?? 'General').toString();
    final unidad = (data['unidad'] ?? 'pieza').toString();
    final existencia = _toInt(data['existencia']);
    final minimo = _toInt(data['stock_minimo']);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: actualDoc.id,
            decoration: const InputDecoration(
              labelText: 'Seleccionar producto',
              border: OutlineInputBorder(),
            ),
            items: docs
                .map(
                  (d) => DropdownMenuItem(
                    value: d.id,
                    child: Text(
                      ((d.data() as Map<String, dynamic>)['nombre'] ?? 'Producto')
                          .toString(),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) onSeleccionarProducto(val);
            },
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text('Código: $codigo'),
                  Text('Categoría: $categoria'),
                  Text('Existencia actual: $existencia $unidad'),
                  Text('Stock mínimo: $minimo $unidad'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Restar 1',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: existencia > 0
                            ? () => onAjustarStock(actualDoc, -1)
                            : null,
                      ),
                      Text('$existencia $unidad'),
                      IconButton(
                        tooltip: 'Sumar 1',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => onAjustarStock(actualDoc, 1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => _abrirDialogoProducto(
                  context,
                  productosRef: productosRef,
                  docExistente: actualDoc,
                ),
                icon: const Icon(Icons.edit),
                label: const Text('Editar'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => onAgregarPedido(actualDoc),
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Agregar a pedido'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await productosRef.doc(actualDoc.id).delete();
                  if (context.mounted) onVolverInicio();
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Eliminar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _abrirDialogoProducto(
  BuildContext context, {
  required CollectionReference productosRef,
  DocumentSnapshot? docExistente,
}) async {
  final data = docExistente?.data() as Map<String, dynamic>?;
  final esEdicion = docExistente != null;

  final nombreCtrl =
      TextEditingController(text: data?['nombre']?.toString() ?? '');
  final codigoCtrl =
      TextEditingController(text: data?['codigo']?.toString() ?? '');
  final categoriaCtrl =
      TextEditingController(text: data?['categoria']?.toString() ?? 'General');
  final existenciaCtrl =
      TextEditingController(text: _toInt(data?['existencia']).toString());
  final minimoCtrl = TextEditingController(
      text: _toInt(data?['stock_minimo'], fallback: 5).toString());
  final unidadCtrl =
      TextEditingController(text: data?['unidad']?.toString() ?? 'pieza');
  final formKey = GlobalKey<FormState>();

  await showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(esEdicion ? 'Editar producto' : 'Nuevo producto'),
      content: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nombreCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Ingresa un nombre'
                    : null,
              ),
              TextFormField(
                controller: codigoCtrl,
                decoration: const InputDecoration(labelText: 'Código'),
              ),
              TextFormField(
                controller: categoriaCtrl,
                decoration: const InputDecoration(labelText: 'Categoría'),
              ),
              TextFormField(
                controller: existenciaCtrl,
                decoration: const InputDecoration(labelText: 'Existencia'),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n < 0) return 'Número válido (>= 0)';
                  return null;
                },
              ),
              TextFormField(
                controller: minimoCtrl,
                decoration: const InputDecoration(labelText: 'Stock mínimo'),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n < 0) return 'Número válido (>= 0)';
                  return null;
                },
              ),
              TextFormField(
                controller: unidadCtrl,
                decoration:
                    const InputDecoration(labelText: 'Unidad (pieza, kg, lt)'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () async {
            if (!formKey.currentState!.validate()) return;

            final payload = {
              'nombre': nombreCtrl.text.trim(),
              'codigo': codigoCtrl.text.trim(),
              'categoria': categoriaCtrl.text.trim().isEmpty
                  ? 'General'
                  : categoriaCtrl.text.trim(),
              'existencia': int.parse(existenciaCtrl.text.trim()),
              'stock_minimo': int.parse(minimoCtrl.text.trim()),
              'unidad': unidadCtrl.text.trim().isEmpty
                  ? 'pieza'
                  : unidadCtrl.text.trim(),
            };

            if (esEdicion) {
              await productosRef.doc(docExistente.id).update(payload);
            } else {
              await productosRef.add(payload);
            }

            if (context.mounted) Navigator.pop(context);
          },
          child: Text(esEdicion ? 'Actualizar' : 'Guardar'),
        ),
      ],
    ),
  );
}