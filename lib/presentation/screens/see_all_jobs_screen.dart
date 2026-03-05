import 'package:flutter/material.dart';
import 'package:realty_soln/presentation/widgets/job_tile.dart';

class SeeAllJobsScreen extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> items;
  final Widget Function(Map<String, dynamic> data) itemRouteBuilder;
  final String? subtitleField;
  final IconData? icon;
  final bool showCompleteButton;
  final List<Map<String, String>> Function(Map<String, dynamic> data)? footerStatsBuilder;
  final String? subtitleOverride;
  final Color? subtitleColor;

  const SeeAllJobsScreen({
    super.key,
    required this.title,
    required this.items,
    required this.itemRouteBuilder,
    this.subtitleField,
    this.icon,
    this.showCompleteButton = false,
    this.footerStatsBuilder,
    this.subtitleOverride,
    this.subtitleColor,
  });

  @override
  State<SeeAllJobsScreen> createState() => _SeeAllJobsScreenState();
}

class _SeeAllJobsScreenState extends State<SeeAllJobsScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _filteredItems = [];

  @override
  void initState() {
    super.initState();
    _filteredItems = widget.items;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredItems = widget.items.where((item) {
        final title = (item['title'] ?? item['ticketTitle'] ?? '').toString().toLowerCase();
        final category = (item['category'] ?? item['ticketCategory'] ?? '').toString().toLowerCase();
        return title.contains(query) || category.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search jobs, categories...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              ),
            ),
          ),
          
          // Items List
          Expanded(
            child: _filteredItems.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off_rounded, size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text(
                          "No results found",
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _filteredItems.length,
                    itemBuilder: (context, index) {
                      final data = _filteredItems[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: JobTile(
                          title: data['title'] ?? data['ticketTitle'] ?? 'Job',
                          subtitle: widget.subtitleOverride ?? (widget.subtitleField != null 
                              ? data[widget.subtitleField] ?? 'N/A' 
                              : 'Job'),
                          subtitleColor: widget.subtitleColor,
                          icon: widget.icon ?? Icons.construction_rounded,
                          jobData: data,
                          showCompleteButton: widget.showCompleteButton,
                          footerStats: widget.footerStatsBuilder?.call(data),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => widget.itemRouteBuilder(data),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
