// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'field_ops_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$MilkSaleModelImpl _$$MilkSaleModelImplFromJson(Map<String, dynamic> json) =>
    _$MilkSaleModelImpl(
      id: json['id'] as String,
      saccoId: json['sacco_id'] as String? ?? '',
      collectorId: (json['collector_id'] as num?)?.toInt() ?? 0,
      customerId: json['customer_id'] as String? ?? '',
      customerType: json['customer_type'] as String?,
      saleDate: json['sale_date'] as String,
      buyerName: json['buyer_name'] as String,
      buyerPhone: json['buyer_phone'] as String?,
      quantityLitres: (json['quantity_litres'] as num?)?.toDouble() ?? 0.0,
      unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      amountPaid: (json['amount_paid'] as num?)?.toDouble() ?? 0.0,
      paymentStatus: json['payment_status'] as String? ?? 'PAID',
      paymentMethod: json['payment_method'] as String? ?? 'CASH',
      voidedAt: json['voided_at'] as String?,
      voidReason: json['void_reason'] as String?,
      notes: json['notes'] as String?,
      createdAt: json['created_at'] as String?,
      collectorName: json['collector_name'] as String?,
      lateReason: json['late_reason'] as String?,
      enteredByName: json['entered_by_name'] as String?,
    );

Map<String, dynamic> _$$MilkSaleModelImplToJson(_$MilkSaleModelImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'sacco_id': instance.saccoId,
      'collector_id': instance.collectorId,
      'customer_id': instance.customerId,
      'customer_type': instance.customerType,
      'sale_date': instance.saleDate,
      'buyer_name': instance.buyerName,
      'buyer_phone': instance.buyerPhone,
      'quantity_litres': instance.quantityLitres,
      'unit_price': instance.unitPrice,
      'total_amount': instance.totalAmount,
      'amount_paid': instance.amountPaid,
      'payment_status': instance.paymentStatus,
      'payment_method': instance.paymentMethod,
      'voided_at': instance.voidedAt,
      'void_reason': instance.voidReason,
      'notes': instance.notes,
      'created_at': instance.createdAt,
      'collector_name': instance.collectorName,
      'late_reason': instance.lateReason,
      'entered_by_name': instance.enteredByName,
    };

_$RecordSaleRequestModelImpl _$$RecordSaleRequestModelImplFromJson(
  Map<String, dynamic> json,
) => _$RecordSaleRequestModelImpl(
  customerId: json['customer_id'] as String,
  saleDate: json['sale_date'] as String?,
  quantityLitres: (json['quantity_litres'] as num).toDouble(),
  unitPrice: (json['unit_price'] as num).toDouble(),
  amountPaid: (json['amount_paid'] as num).toDouble(),
  paymentMethod: json['payment_method'] as String? ?? 'CASH',
  notes: json['notes'] as String?,
  cashAccountId: json['cash_account_id'] as String?,
  collectorId: (json['collector_id'] as num?)?.toInt(),
  lateReason: json['late_reason'] as String?,
);

Map<String, dynamic> _$$RecordSaleRequestModelImplToJson(
  _$RecordSaleRequestModelImpl instance,
) => <String, dynamic>{
  'customer_id': instance.customerId,
  'sale_date': instance.saleDate,
  'quantity_litres': instance.quantityLitres,
  'unit_price': instance.unitPrice,
  'amount_paid': instance.amountPaid,
  'payment_method': instance.paymentMethod,
  'notes': instance.notes,
  if (instance.cashAccountId case final value?) 'cash_account_id': value,
  if (instance.collectorId case final value?) 'collector_id': value,
  if (instance.lateReason case final value?) 'late_reason': value,
};

_$MilkSpoilageModelImpl _$$MilkSpoilageModelImplFromJson(
  Map<String, dynamic> json,
) => _$MilkSpoilageModelImpl(
  id: json['id'] as String,
  saccoId: json['sacco_id'] as String? ?? '',
  collectorId: (json['collector_id'] as num?)?.toInt() ?? 0,
  spoilageDate: json['spoilage_date'] as String,
  quantityLitres: (json['quantity_litres'] as num?)?.toDouble() ?? 0.0,
  reason: json['reason'] as String,
  notes: json['notes'] as String?,
  createdAt: json['created_at'] as String?,
  collectorName: json['collector_name'] as String?,
  lateReason: json['late_reason'] as String?,
  enteredByName: json['entered_by_name'] as String?,
);

Map<String, dynamic> _$$MilkSpoilageModelImplToJson(
  _$MilkSpoilageModelImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'sacco_id': instance.saccoId,
  'collector_id': instance.collectorId,
  'spoilage_date': instance.spoilageDate,
  'quantity_litres': instance.quantityLitres,
  'reason': instance.reason,
  'notes': instance.notes,
  'created_at': instance.createdAt,
  'collector_name': instance.collectorName,
  'late_reason': instance.lateReason,
  'entered_by_name': instance.enteredByName,
};

_$RecordSpoilageRequestModelImpl _$$RecordSpoilageRequestModelImplFromJson(
  Map<String, dynamic> json,
) => _$RecordSpoilageRequestModelImpl(
  spoilageDate: json['spoilage_date'] as String,
  quantityLitres: (json['quantity_litres'] as num).toDouble(),
  reason: json['reason'] as String,
  notes: json['notes'] as String?,
  collectorId: (json['collector_id'] as num?)?.toInt(),
  lateReason: json['late_reason'] as String?,
);

Map<String, dynamic> _$$RecordSpoilageRequestModelImplToJson(
  _$RecordSpoilageRequestModelImpl instance,
) => <String, dynamic>{
  'spoilage_date': instance.spoilageDate,
  'quantity_litres': instance.quantityLitres,
  'reason': instance.reason,
  'notes': instance.notes,
  if (instance.collectorId case final value?) 'collector_id': value,
  if (instance.lateReason case final value?) 'late_reason': value,
};

_$ReconciliationModelImpl _$$ReconciliationModelImplFromJson(
  Map<String, dynamic> json,
) => _$ReconciliationModelImpl(
  collectorId: (json['collector_id'] as num?)?.toInt() ?? 0,
  collectorName: json['collector_name'] as String? ?? '',
  date: json['date'] as String? ?? '',
  totalCollectedLitres:
      (json['total_collected_litres'] as num?)?.toDouble() ?? 0.0,
  totalSoldLitres: (json['total_sold_litres'] as num?)?.toDouble() ?? 0.0,
  totalSpoiledLitres: (json['total_spoiled_litres'] as num?)?.toDouble() ?? 0.0,
  totalReceivedLitres:
      (json['total_received_litres'] as num?)?.toDouble() ?? 0.0,
  totalTransferredOutLitres:
      (json['total_transferred_out_litres'] as num?)?.toDouble() ?? 0.0,
  unaccountedLitres: (json['unaccounted_litres'] as num?)?.toDouble() ?? 0.0,
  balanceStatus: json['balance_status'] as String? ?? 'BALANCED',
  totalSalesAmount: (json['total_sales_amount'] as num?)?.toDouble() ?? 0.0,
  cashReceivedAmount: (json['cash_received_amount'] as num?)?.toDouble() ?? 0.0,
  creditSalesAmount: (json['credit_sales_amount'] as num?)?.toDouble() ?? 0.0,
  salesByCustomerType:
      (json['sales_by_customer_type'] as List<dynamic>?)
          ?.map(
            (e) => CustomerTypeTotalModel.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      const [],
  totalPurchasesAmount:
      (json['total_purchases_amount'] as num?)?.toDouble() ?? 0.0,
  transfers:
      (json['transfers'] as List<dynamic>?)
          ?.map((e) => MilkTransferModel.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$$ReconciliationModelImplToJson(
  _$ReconciliationModelImpl instance,
) => <String, dynamic>{
  'collector_id': instance.collectorId,
  'collector_name': instance.collectorName,
  'date': instance.date,
  'total_collected_litres': instance.totalCollectedLitres,
  'total_sold_litres': instance.totalSoldLitres,
  'total_spoiled_litres': instance.totalSpoiledLitres,
  'total_received_litres': instance.totalReceivedLitres,
  'total_transferred_out_litres': instance.totalTransferredOutLitres,
  'unaccounted_litres': instance.unaccountedLitres,
  'balance_status': instance.balanceStatus,
  'total_sales_amount': instance.totalSalesAmount,
  'cash_received_amount': instance.cashReceivedAmount,
  'credit_sales_amount': instance.creditSalesAmount,
  'sales_by_customer_type': instance.salesByCustomerType,
  'total_purchases_amount': instance.totalPurchasesAmount,
  'transfers': instance.transfers,
};
