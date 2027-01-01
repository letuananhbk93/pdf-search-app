// Supplier names as shown in the COLOR TABLES sidebar
const List<String> dailyDefectSuppliers = ['Thien Hong', 'Tam Viet', 'Dinh Thieu', 'MaiHome'];

// Maximum photos per defect; the backend enforces the same limit
const int dailyDefectMaxPhotos = 10;

// Display format used in the pop-ups: dd/mm/yyyy
String formatDefectDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

// Format sent to the backend and used in file names: yyyy-MM-dd
String isoDefectDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
