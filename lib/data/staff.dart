class Staff {
  final String name, id, mobile, email, role, status;
  final Set<String> assignments;
  const Staff(
    this.name,
    this.id,
    this.mobile,
    this.email,
    this.role,
    this.status,
    this.assignments,
  );
}

const fieldStaff = 'Field staff',
    controlStaff = 'Control room',
    temporary = 'Temp password';
const initialStaff = [
  Staff(
    'Arjun Nair',
    'FD-NTR-1042',
    '',
    'arjun.nair@forestdept.gov.in',
    fieldStaff,
    'Active',
    {'NTR-S-0020', 'NTR-S-0014', 'NTR-S-009'},
  ),
  Staff(
    'Priya Menon',
    'FD-NTR-1058',
    '',
    'priya.menon@forestdept.gov.in',
    fieldStaff,
    temporary,
    {'NTR-S-0020'},
  ),
  Staff(
    'Raghavendra Kulkarni',
    'CR-NTR-0204',
    '+91 94481 77210',
    'raghav.k@forestdept.gov.in',
    controlStaff,
    'Active',
    {},
  ),
  Staff(
    'Suresh Babu',
    'FD-NTR-0981',
    '',
    'suresh.babu@forestdept.gov.in',
    fieldStaff,
    'Inactive',
    {},
  ),
];
