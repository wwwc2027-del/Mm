insert into public.erp_screen_permission_catalog
  (permission_key, screen_key, screen_name, action_key, is_active)
values
  ('dashboard_view','dashboard','اللوحة الرئيسية','view',true),
  ('menu_system_setup_view','menu_system_setup','تهيئة النظام','view',true),
  ('menu_system_admin_view','menu_system_admin','إدارة النظام','view',true),
  ('menu_general_ledger_view','menu_general_ledger','الأستاذ العام','view',true),
  ('menu_inventory_view','menu_inventory','نظام المخزون','view',true),
  ('menu_suppliers_view','menu_suppliers','نظام الموردين','view',true),
  ('menu_customers_view','menu_customers','نظام العملاء','view',true),
  ('menu_sales_view','menu_sales','المبيعات','view',true),
  ('menu_purchases_view','menu_purchases','المشتريات','view',true),
  ('menu_hr_view','menu_hr','الموارد البشرية','view',true),
  ('menu_assets_view','menu_assets','الأصول','view',true),
  ('menu_projects_view','menu_projects','المشاريع والتكاليف','view',true),
  ('menu_manufacturing_view','menu_manufacturing','النظام الصناعي','view',true),
  ('menu_reports_view','menu_reports','التقارير والمعلومات','view',true)
on conflict (permission_key) do update
set screen_key=excluded.screen_key, screen_name=excluded.screen_name,
    action_key=excluded.action_key, is_active=true;