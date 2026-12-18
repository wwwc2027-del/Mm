-- Read-only preflight for IASINVT003: stock, valuation and account mapping.
create or replace function public.get_stock_issue_readiness(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
 v_user uuid := (select auth.uid());
 v_order public.stock_issue_orders%rowtype;
 v_lines jsonb;
 v_ready boolean;
 v_total numeric;
 v_line_count integer;
begin
 if v_user is null then
  raise exception 'AUTH_REQUIRED' using errcode='28000';
 end if;
 select * into v_order
 from public.stock_issue_orders
 where id=p_order_id
 for share;
 if not found then raise exception 'STOCK_ISSUE_NOT_FOUND'; end if;
 if not private.has_stock_issue_permission(v_order.workspace_id,'stock_issue_view') then
  raise exception 'STOCK_ISSUE_VIEW_PERMISSION_DENIED' using errcode='42501';
 end if;
 if v_order.posted then
  return jsonb_build_object('success',true,'ready',false,'already_posted',true,'issue_no',v_order.issue_no,'lines','[]'::jsonb,'total_estimated_cost',null);
 end if;
 with readiness as (
  select i.line_no,i.item_code,i.item_name,i.warehouse,i.quantity,
         b.available_qty,b.average_unit_cost,b.valuation_status,
         m.inventory_account_code,m.issue_expense_account_code,
         (b.id is not null and b.available_qty >= i.quantity
          and b.valuation_status='valued' and b.average_unit_cost is not null
          and m.id is not null) as line_ready,
         case when b.id is not null and b.valuation_status='valued' and b.average_unit_cost is not null
              then round(i.quantity*b.average_unit_cost,2) else null end as estimated_cost
  from public.stock_issue_items i
  left join public.stock_balances b
   on b.workspace_id=v_order.workspace_id and b.item_code=i.item_code and b.warehouse=i.warehouse
  left join public.inventory_item_account_map m
   on m.workspace_id=v_order.workspace_id and m.item_code=i.item_code
  where i.order_id=p_order_id
 )
 select count(*),
        coalesce(bool_and(line_ready),false),
        coalesce(sum(estimated_cost) filter (where estimated_cost is not null),0),
        coalesce(jsonb_agg(jsonb_build_object(
          'line_no',line_no,'item_code',item_code,'item_name',item_name,'warehouse',warehouse,
          'quantity',quantity,'available_qty',available_qty,'average_unit_cost',average_unit_cost,
          'valuation_status',valuation_status,'estimated_cost',estimated_cost,
          'inventory_account_code',inventory_account_code,'issue_expense_account_code',issue_expense_account_code,
          'line_ready',line_ready
        ) order by line_no),'[]'::jsonb)
 into v_line_count,v_ready,v_total,v_lines
 from readiness;
 if v_line_count=0 then raise exception 'STOCK_ISSUE_EMPTY'; end if;
 return jsonb_build_object('success',true,'ready',v_ready,'already_posted',false,
  'issue_no',v_order.issue_no,'line_count',v_line_count,
  'total_estimated_cost',case when v_ready then v_total else null end,'lines',v_lines);
end;
$function$;
revoke all on function public.get_stock_issue_readiness(uuid) from public, anon;
grant execute on function public.get_stock_issue_readiness(uuid) to authenticated;
