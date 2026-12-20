import 'package:printpick/print_order.dart';

//sample records only
const activeSampleOrders = [
  PrintOrder(
    reference: 'REF-0012',
    filename: 'Assignment.pdf',
    service: 'Document Printing',
    status: 'Printing',
    paymentMethod: 'GCash · Online Payment',
    paymentStatus: 'Paid online',
    price: 60,
    pickup: 'Dec 8, 10:30 AM',
  ),
  PrintOrder(
    reference: 'REF-0013',
    filename: 'Research Paper.docx',
    service: 'Document Printing',
    status: 'Pending',
    paymentMethod: 'Pay at Shop',
    paymentStatus: 'Payment due at pickup',
    price: 150,
    pickup: 'Dec 8, 1:00 PM',
  ),
  PrintOrder(
    reference: 'REF-0014',
    filename: 'ID_Picture.jpg',
    service: 'ID Picture Printing',
    status: 'Ready for Pickup',
    paymentMethod: 'QR Ph · Online Payment',
    paymentStatus: 'Paid online',
    price: 80,
    pickup: 'Dec 7, 3:30 PM',
  ),
];

const completedSampleOrders = [
  PrintOrder(
    reference: 'REF-0011',
    filename: 'Laboratory Activity.pdf',
    service: 'Document Printing',
    status: 'Picked Up',
    paymentMethod: 'Pay at Shop',
    paymentStatus: 'Paid at Shop',
    price: 75,
    pickup: 'Dec 6, 2:00 PM',
  ),
  PrintOrder(
    reference: 'REF-0010',
    filename: 'Project Proposal.docx',
    service: 'Document Printing',
    status: 'Picked Up',
    paymentMethod: 'GCash · Online Payment',
    paymentStatus: 'Paid online',
    price: 120,
    pickup: 'Dec 5, 10:30 AM',
  ),
  PrintOrder(
    reference: 'REF-0009',
    filename: 'ID_Picture.jpg',
    service: 'ID Picture Printing',
    status: 'Picked Up',
    paymentMethod: 'Pay at Shop',
    paymentStatus: 'Paid at Shop',
    price: 40,
    pickup: 'Dec 4, 3:00 PM',
  ),
];
