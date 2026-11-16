import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'mesh_network.dart';

class GraphNode {
  final String id;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  
  GraphNode(this.id, this.x, this.y);
}

class MeshMapScreen extends StatefulWidget {
  final String myUniqueId;
  const MeshMapScreen({super.key, required this.myUniqueId});

  @override
  State<MeshMapScreen> createState() => _MeshMapScreenState();
}

class _MeshMapScreenState extends State<MeshMapScreen> with SingleTickerProviderStateMixin {
  late Ticker _ticker;
  
  final Map<String, GraphNode> _nodes = {};
  List<List<String>> _edges = [];
  
  // Physics 
  final double repulsion = 3000.0;
  final double springLength = 120.0;
  final double springStiffness = 0.05;
  final double damping = 0.85;

  Size _screenSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _buildGraph();
    MeshNetworkService.instance.onTopologyChanged = () {
      if (mounted) {
        setState(() {
          _buildGraph();
        });
      }
    };
    
    _ticker = createTicker(_onTick);
    _ticker.start();
  }

  void _buildGraph() {
    final topology = MeshNetworkService.instance.meshTopology;
    
    // unique id coillect karna 
    Set<String> allIds = {widget.myUniqueId};
    for (var entry in topology.entries) {
      allIds.add(entry.key);
      allIds.addAll(entry.value);
    }
    
    // Add missing nodes
    final random = Random();
    for (String id in allIds) {
      if (!_nodes.containsKey(id)) {
        _nodes[id] = GraphNode(
          id,
          random.nextDouble() * 300 + 100, // random start pos
          random.nextDouble() * 300 + 100,
        );
      }
    }
    
    
    _nodes.removeWhere((key, value) => !allIds.contains(key));
    
    // edge build karke duplicate hatana 
    _edges.clear();
    Set<String> seenEdges = {};
    
    for (var entry in topology.entries) {
      String from = entry.key;
      for (String to in entry.value) {
        // Create a unique key for the edge regardless of direction
        String edgeKey = from.compareTo(to) < 0 ? '${from}_$to' : '${to}_$from';
        if (!seenEdges.contains(edgeKey)) {
          seenEdges.add(edgeKey);
          _edges.add([from, to]);
        }
      }
    }
  }

  void _onTick(Duration elapsed) {
    if (_nodes.isEmpty) return;
    
    final nodesList = _nodes.values.toList();
    
    // 1. Repulsion (Coulomb)
    for (int i = 0; i < nodesList.length; i++) {
      for (int j = i + 1; j < nodesList.length; j++) {
        var n1 = nodesList[i];
        var n2 = nodesList[j];
        
        double dx = n1.x - n2.x;
        double dy = n1.y - n2.y;
        double distSq = dx * dx + dy * dy;
        
        if (distSq == 0) distSq = 0.01;
        if (distSq < 60000) { // Only repel if somewhat close
          double force = repulsion / distSq;
          double dist = sqrt(distSq);
          double fx = force * dx / dist;
          double fy = force * dy / dist;
          
          n1.vx += fx;
          n1.vy += fy;
          n2.vx -= fx;
          n2.vy -= fy;
        }
      }
    }
    
    
    for (var edge in _edges) {
      var n1 = _nodes[edge[0]];
      var n2 = _nodes[edge[1]];
      if (n1 == null || n2 == null) continue;
      
      double dx = n2.x - n1.x;
      double dy = n2.y - n1.y;
      double dist = sqrt(dx * dx + dy * dy);
      
      if (dist > 0) {
        double force = (dist - springLength) * springStiffness;
        double fx = force * dx / dist;
        double fy = force * dy / dist;
        
        n1.vx += fx;
        n1.vy += fy;
        n2.vx -= fx;
        n2.vy -= fy;
      }
    }
    
    
    double cx = _screenSize.width > 0 ? _screenSize.width / 2 : 200;
    double cy = _screenSize.height > 0 ? _screenSize.height / 2 : 400;
    
    for (var node in nodesList) {
      double dx = cx - node.x;
      double dy = cy - node.y;
      node.vx += dx * 0.005; // weak gravity to center
      node.vy += dy * 0.005;
    }
    
    
    for (var node in nodesList) {
      node.vx *= damping;
      node.vy *= damping;
      node.x += node.vx;
      node.y += node.vy;
    }
    
    if (mounted) {
      setState(() {}); // Redraw
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    MeshNetworkService.instance.onTopologyChanged = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _screenSize = MediaQuery.of(context).size;
    
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      appBar: AppBar(
        title: const Text('Live Mesh Map', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        children: [
          InteractiveViewer(
            boundaryMargin: const EdgeInsets.all(double.infinity),
            minScale: 0.1,
            maxScale: 4.0,
            child: CustomPaint(
              painter: GraphPainter(
                nodes: _nodes.values.toList(),
                edges: _edges,
                myUniqueId: widget.myUniqueId,
              ),
              size: Size.infinite,
            ),
          ),
          Positioned(
            bottom: 20,
            left: 20,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8)
              ),
              child: const Text(
                "Pinch to zoom, drag to pan.",
                style: TextStyle(color: Colors.white70),
              ),
            ),
          )
        ],
      ),
    );
  }
}

class GraphPainter extends CustomPainter {
  final List<GraphNode> nodes;
  final List<List<String>> edges;
  final String myUniqueId;

  GraphPainter({required this.nodes, required this.edges, required this.myUniqueId});

  @override
  void paint(Canvas canvas, Size size) {
    final edgePaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
      
    final nodePaint = Paint()
      ..color = const Color(0xFF42A5F5)
      ..style = PaintingStyle.fill;
      
    final myNodePaint = Paint()
      ..color = const Color(0xFF66BB6A)
      ..style = PaintingStyle.fill;

    // Draw edges
    for (var edge in edges) {
      var n1 = nodes.cast<GraphNode?>().firstWhere((n) => n?.id == edge[0], orElse: () => null);
      var n2 = nodes.cast<GraphNode?>().firstWhere((n) => n?.id == edge[1], orElse: () => null);
      
      if (n1 != null && n2 != null) {
        canvas.drawLine(Offset(n1.x, n1.y), Offset(n2.x, n2.y), edgePaint);
      }
    }

    
    for (var node in nodes) {
      bool isMe = node.id == myUniqueId;
      
      canvas.drawCircle(Offset(node.x, node.y), 24.0, isMe ? myNodePaint : nodePaint);
      
      
      final textPainter = TextPainter(
        text: TextSpan(
          text: node.id.length > 5 ? node.id.substring(0, 5) : node.id,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(node.x - textPainter.width / 2, node.y - textPainter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant GraphPainter oldDelegate) => true;
}
