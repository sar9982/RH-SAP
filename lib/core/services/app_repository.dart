import 'package:flutter/material.dart';
import '../data/mock_data.dart';
import '../models/app_notification.dart';
import '../models/employee.dart';
import '../models/leave_request.dart';
import '../models/payslip.dart';
import 'auth_service.dart';

class AppRepository extends ChangeNotifier {
  AppRepository._()
      : _employees = List<Employee>.from(MockData.employees),
        _leaveRequests = List<LeaveRequest>.from(MockData.leaveRequests),
        _payslips = List<Payslip>.from(MockData.payslips),
        _attendance = List<AttendanceRecord>.from(MockData.attendance),
        _notifications = _initialNotifications;

  static final AppRepository instance = AppRepository._();

  final List<Employee> _employees;
  final List<LeaveRequest> _leaveRequests;
  final List<Payslip> _payslips;
  final List<AttendanceRecord> _attendance;
  final List<AppNotification> _notifications;

  List<Employee> get employees => List.unmodifiable(_employees);
  List<LeaveRequest> get leaveRequests => List.unmodifiable(_leaveRequests);
  List<Payslip> get payslips => List.unmodifiable(_payslips);
  List<AttendanceRecord> get attendance => List.unmodifiable(_attendance);
  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  Employee employeeById(String id) => _employees.firstWhere(
        (e) => e.id == id,
        orElse: () => _employees.first,
      );

  Employee get currentEmployee {
    final id = AuthService.instance.currentAccount?.employeeId ?? 'EMP001';
    return employeeById(id);
  }

  Map<Department, int> get employeesByDepartment {
    final map = <Department, int>{};
    for (final employee in _employees) {
      map[employee.department] = (map[employee.department] ?? 0) + 1;
    }
    return map;
  }

  int get activeCount =>
      _employees.where((e) => e.status == EmployeeStatus.active).length;

  int get onLeaveCount =>
      _employees.where((e) => e.status == EmployeeStatus.onLeave).length;

  int get pendingLeaveCount =>
      _leaveRequests.where((l) => l.status == LeaveStatus.pending).length;

  List<LeaveRequest> leaveRequestsFor(String employeeId) => _leaveRequests
      .where((request) => request.employeeId == employeeId)
      .toList();

  List<LeaveRequest> teamLeaveRequestsFor(String employeeId) =>
      _leaveRequests.where((request) => request.employeeId != employeeId).toList();

  List<Payslip> payslipsFor(String employeeId) {
    final filtered =
        _payslips.where((payslip) => payslip.employeeId == employeeId).toList();
    return filtered.isEmpty ? List<Payslip>.from(_payslips) : filtered;
  }

  Employee addEmployee({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String position,
    required Department department,
    required ContractType contractType,
    required double salary,
  }) {
    final id = 'EMP${(_employees.length + 1).toString().padLeft(3, '0')}';
    final colors = ['3949AB', '00897B', 'E91E63', 'F57C00', '5E35B1'];
    final employee = Employee(
      id: id,
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      email: email.trim().toLowerCase(),
      phone: phone.trim(),
      position: position.trim(),
      department: department,
      status: EmployeeStatus.active,
      contractType: contractType,
      hireDate: DateTime.now(),
      salary: salary,
      managerId: AuthService.instance.currentEmployee.id,
      avatarColor: colors[_employees.length % colors.length],
      leaveBalance: 30,
      performanceScore: 3.5,
    );
    _employees.insert(0, employee);
    _addNotification(
      title: 'New employee added',
      body: '${employee.fullName} joined ${employee.departmentLabel}.',
      icon: Icons.person_add_rounded,
      color: Colors.indigo,
      target: NotificationTarget.employees,
    );
    notifyListeners();
    return employee;
  }

  LeaveRequest submitLeaveRequest({
    required LeaveType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) {
    final employee = currentEmployee;
    final request = LeaveRequest(
      id: 'LR${(_leaveRequests.length + 1).toString().padLeft(3, '0')}',
      employeeId: employee.id,
      employeeName: employee.fullName,
      type: type,
      status: LeaveStatus.pending,
      startDate: startDate,
      endDate: endDate,
      reason: reason.trim(),
      requestedAt: DateTime.now(),
    );
    _leaveRequests.insert(0, request);
    _addNotification(
      title: 'Leave request submitted',
      body: '${employee.fullName} requested ${request.durationDays} day(s).',
      icon: Icons.pending_actions_rounded,
      color: Colors.orange,
      target: NotificationTarget.leave,
    );
    notifyListeners();
    return request;
  }

  void reviewLeaveRequest(String requestId, LeaveStatus status) {
    final index = _leaveRequests.indexWhere((request) => request.id == requestId);
    if (index == -1) return;
    final reviewer = AuthService.instance.currentEmployee.fullName;
    final reviewed = _leaveRequests[index].copyWith(
      status: status,
      approvedBy: reviewer,
    );
    _leaveRequests[index] = reviewed;

    if (status == LeaveStatus.approved) {
      _decrementLeaveBalance(reviewed.employeeId, reviewed.durationDays);
    }

    _addNotification(
      title: status == LeaveStatus.approved
          ? 'Leave request approved'
          : 'Leave request rejected',
      body: '${reviewed.employeeName}: ${reviewed.typeLabel}.',
      icon: status == LeaveStatus.approved
          ? Icons.check_circle_rounded
          : Icons.cancel_rounded,
      color: status == LeaveStatus.approved ? Colors.green : Colors.red,
      target: NotificationTarget.leave,
    );
    notifyListeners();
  }

  void cancelLeaveRequest(String requestId) {
    final index = _leaveRequests.indexWhere((request) => request.id == requestId);
    if (index == -1) return;
    _leaveRequests[index] =
        _leaveRequests[index].copyWith(status: LeaveStatus.cancelled);
    notifyListeners();
  }

  void updateCurrentEmployeeContact({
    required String phone,
    required String position,
  }) {
    final account = AuthService.instance.currentAccount;
    if (account == null) return;
    final index = _employees.indexWhere((e) => e.id == account.employeeId);
    if (index == -1) return;
    _employees[index] = _employees[index].copyWith(
      phone: phone.trim(),
      position: position.trim(),
    );
    notifyListeners();
  }

  void markNotificationRead(String id) {
    final index = _notifications.indexWhere((notification) => notification.id == id);
    if (index == -1) return;
    _notifications[index] = _notifications[index].copyWith(isRead: true);
    notifyListeners();
  }

  void markAllNotificationsRead() {
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  void deleteNotification(String id) {
    _notifications.removeWhere((notification) => notification.id == id);
    notifyListeners();
  }

  void addInfoNotification({
    required String title,
    required String body,
    NotificationTarget target = NotificationTarget.none,
  }) {
    _addNotification(
      title: title,
      body: body,
      icon: Icons.info_outline_rounded,
      color: Colors.blueGrey,
      target: target,
    );
    notifyListeners();
  }

  void _decrementLeaveBalance(String employeeId, int days) {
    final index = _employees.indexWhere((employee) => employee.id == employeeId);
    if (index == -1) return;
    final employee = _employees[index];
    _employees[index] = employee.copyWith(
      leaveBalance: (employee.leaveBalance - days).clamp(0, 30).toInt(),
    );
  }

  void _addNotification({
    required String title,
    required String body,
    required IconData icon,
    required Color color,
    required NotificationTarget target,
  }) {
    _notifications.insert(
      0,
      AppNotification(
        id: 'N${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        body: body,
        time: DateTime.now(),
        icon: icon,
        color: color,
        target: target,
      ),
    );
  }

  static List<AppNotification> get _initialNotifications => [
        AppNotification(
          id: '1',
          title: 'Leave request approved',
          body: 'Your annual leave request for July 14-18 has been approved.',
          time: DateTime.now().subtract(const Duration(minutes: 20)),
          icon: Icons.check_circle_rounded,
          color: Colors.green,
          target: NotificationTarget.leave,
        ),
        AppNotification(
          id: '2',
          title: 'New pending request',
          body: 'Fatima Zahra requested 6 days annual leave.',
          time: DateTime.now().subtract(const Duration(hours: 2)),
          icon: Icons.pending_actions_rounded,
          color: Colors.orange,
          target: NotificationTarget.leave,
        ),
        AppNotification(
          id: '3',
          title: 'Payslip available',
          body: 'Your payslip for May 2026 is ready.',
          time: DateTime.now().subtract(const Duration(days: 1)),
          icon: Icons.receipt_long_rounded,
          color: Colors.indigo,
          target: NotificationTarget.payroll,
          isRead: true,
        ),
      ];
}
