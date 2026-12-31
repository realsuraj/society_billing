import '../domain/operations.dart';
import '../domain/society.dart';

List<Society> demoSocieties() => [
  cedar(),
  Society.create('demo2', {
    'Name': 'Demo Maple Court CHS',
    'City': 'Pune',
  }, 2026),
];

Society cedar() {
  final s = Society.create('demo1', {
    'Name': 'Demo Cedar Heights CHS Ltd',
    'City': 'Mumbai',
  }, 2026);
  void add(String kind, Fields data) => s.apply(2026, Save(kind, data));
  add('Buildings', {'Name': 'Cedar Tower'});
  add('Wings', {'Code': 'A', 'Building': 'Cedar Tower'});
  add('Membership Category', {'Name': 'Owner', 'Fee': '100'});
  for (final head in ['Maintenance', 'Water']) {
    add(charge, {
      'Name': head,
      'Rate': head == 'Water' ? '500' : '2500',
      'Basis': 'Fixed',
    });
  }
  for (final (code, name, size) in [
    ('A101', 'Aarav Joshi', 650),
    ('A102', 'Nisha Mehta', 950),
    ('A201', 'Kabir Shah', 650),
    ('A202', 'Riya Kulkarni', 1025),
  ]) {
    add(flat, {
      'Number': code,
      'Wing': 'A',
      'Area': '$size',
      'Terrace': code == 'A202' ? '75' : '0',
      'BHK': size == 650 ? '1' : '2',
      'Usage': 'Residential',
    });
    add('Membership', {
      'Membership number': 'M-$code',
      'Member status': 'Inactive',
      'Flat': code,
      'Category': 'Owner',
      'Full name': 'Demo $name',
      'Join date': '2026-04-01',
    });
    add(owner, {
      'Name': 'Demo $name',
      'Flat': code,
      'Start date': '2026-04-01',
    });
    for (final head in s.list(charge)) {
      add(allocation, {'Charge': head.name, 'Flat': code});
    }
  }
  add('Complaints', {
    'Title': 'Demo lift service request',
    'Flat': 'A101',
    'Status': 'Open',
  });
  add('Parking', {
    'Slot': 'P01',
    'Flat': 'A101',
    'Vehicle': 'DEMO-CAR-001',
    'Class': '4 wheeler',
  });
  add('Tenant', {
    'Name': 'Demo Vihaan Rao',
    'Flat': 'A202',
    'Start date': '2026-04-01',
    'End date': '2027-02-28',
  });
  add(policy, {'Bill day': '1', 'Due after days': '15'});
  return s;
}
