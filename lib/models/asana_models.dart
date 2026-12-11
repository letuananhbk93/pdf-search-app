/// Models for ASANA task integration with incomplete colors
library;

class IncompleteColor {
  final String orderNo;
  final String? shipTo;
  final String poNumber;
  final String? product;
  final String color;
  final String? qty;
  final String? size;
  final String status; // 'found_incomplete', 'not_found'
  final String? asanaTaskLink;
  final String? asanaTaskId;
  final String? asanaTaskName;

  IncompleteColor({
    required this.orderNo,
    this.shipTo,
    required this.poNumber,
    this.product,
    required this.color,
    this.qty,
    this.size,
    this.status = 'not_found',
    this.asanaTaskLink,
    this.asanaTaskId,
    this.asanaTaskName,
  });

  factory IncompleteColor.fromJson(Map<String, dynamic> json) {
    return IncompleteColor(
      orderNo: json['order_no'] ?? '',
      shipTo: json['ship_to'],
      poNumber: json['po_number'] ?? '',
      product: json['product'],
      color: json['color'] ?? 'TBC',
      qty: json['qty'],
      size: json['size'],
      status: json['status'] ?? 'not_found',
      asanaTaskLink: json['asana_task_link'],
      asanaTaskId: json['asana_task_id'],
      asanaTaskName: json['asana_task_name'],
    );
  }

  Map<String, dynamic> toJson() => {
    'order_no': orderNo,
    'ship_to': shipTo,
    'po_number': poNumber,
    'product': product,
    'color': color,
    'qty': qty,
    'size': size,
    'status': status,
    'asana_task_link': asanaTaskLink,
    'asana_task_id': asanaTaskId,
    'asana_task_name': asanaTaskName,
  };
}

class AsanaTask {
  final String id;
  final String name;
  final String permalink;
  final bool isCompleted;

  AsanaTask({
    required this.id,
    required this.name,
    required this.permalink,
    required this.isCompleted,
  });

  factory AsanaTask.fromJson(Map<String, dynamic> json) {
    return AsanaTask(
      id: json['gid'] ?? json['id'] ?? '',
      name: json['name'] ?? '',
      permalink: json['permalink_url'] ?? '',
      isCompleted: json['completed'] ?? false,
    );
  }
}
