-- Reproducible source for the production hardening applied on 2026-12-19.
-- Requires the existing private.has_stock_issue_permission(uuid,text) helper.

CREATE OR REPLACE FUNCTION public.set_inventory_item_accounts(
  p_workspace_id uuid,
  p_item_code text,
  p_inventory_account_code text,
  p_issue_expense_account_code text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_accounts jsonb;
  v_inv jsonb;
  v_exp jsonb;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING errcode = '28000';
  END IF;

  IF NOT private.has_stock_issue_permission(
    p_workspace_id,
    'stock_issue_manage_accounts'
  ) THEN
    RAISE EXCEPTION 'STOCK_ACCOUNT_MAP_PERMISSION_DENIED' USING errcode = '42501';
  END IF;

  IF coalesce(btrim(p_item_code), '') = '' THEN
    RAISE EXCEPTION 'ITEM_CODE_REQUIRED';
  END IF;

  IF coalesce(btrim(p_inventory_account_code), '') = ''
     OR coalesce(btrim(p_issue_expense_account_code), '') = '' THEN
    RAISE EXCEPTION 'STOCK_ACCOUNT_CODES_REQUIRED';
  END IF;

  SELECT payload->'accounts'
    INTO v_accounts
    FROM public.erp_module_data
   WHERE workspace_id = p_workspace_id
     AND module_key = 'accounting';

  IF v_accounts IS NULL OR jsonb_typeof(v_accounts) <> 'array' THEN
    RAISE EXCEPTION 'CHART_OF_ACCOUNTS_NOT_FOUND';
  END IF;

  SELECT a INTO v_inv
    FROM jsonb_array_elements(v_accounts) a
   WHERE a->>'code' = btrim(p_inventory_account_code)
     AND coalesce(a->>'typeCode', '') = '2'
   LIMIT 1;

  SELECT a INTO v_exp
    FROM jsonb_array_elements(v_accounts) a
   WHERE a->>'code' = btrim(p_issue_expense_account_code)
     AND coalesce(a->>'typeCode', '') = '2'
   LIMIT 1;

  IF v_inv IS NULL THEN
    RAISE EXCEPTION 'INVENTORY_ACCOUNT_NOT_POSTABLE_LEAF';
  END IF;
  IF v_exp IS NULL THEN
    RAISE EXCEPTION 'ISSUE_EXPENSE_ACCOUNT_NOT_POSTABLE_LEAF';
  END IF;

  INSERT INTO public.inventory_item_account_map (
    workspace_id, item_code, inventory_account_code,
    issue_expense_account_code, created_by, updated_by
  )
  VALUES (
    p_workspace_id, btrim(p_item_code), btrim(p_inventory_account_code),
    btrim(p_issue_expense_account_code), v_user, v_user
  )
  ON CONFLICT (workspace_id, item_code) DO UPDATE
    SET inventory_account_code = excluded.inventory_account_code,
        issue_expense_account_code = excluded.issue_expense_account_code,
        updated_by = v_user,
        updated_at = clock_timestamp();

  INSERT INTO public.erp_audit_log(actor_id, action, details)
  VALUES (
    v_user,
    'stock_item_accounts_mapped',
    jsonb_build_object(
      'workspace_id', p_workspace_id,
      'item_code', btrim(p_item_code),
      'inventory_account', btrim(p_inventory_account_code),
      'issue_expense_account', btrim(p_issue_expense_account_code)
    )
  );

  RETURN jsonb_build_object(
    'success', true,
    'item_code', btrim(p_item_code),
    'inventory_account_code', btrim(p_inventory_account_code),
    'issue_expense_account_code', btrim(p_issue_expense_account_code)
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.set_inventory_item_accounts(uuid, text, text, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_inventory_item_accounts(uuid, text, text, text)
  TO authenticated;
