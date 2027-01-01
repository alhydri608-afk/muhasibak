class AccountInvoice {
  const AccountInvoice({
    required this.id,
    required this.invoiceNumber,
    required this.invoiceDate,
    required this.totalYer,
    required this.paidYer,
    required this.remainingYer,
  });

  final int id;
  final String invoiceNumber;
  final String invoiceDate;
  final int totalYer;
  final int paidYer;
  final int remainingYer;
}
