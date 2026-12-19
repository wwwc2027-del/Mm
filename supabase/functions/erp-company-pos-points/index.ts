import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const cors=(req:Request)=>({"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":req.headers.get("Access-Control-Request-Headers")||"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Access-Control-Max-Age":"86400","Vary":"Origin"});
const reply=(req:Request,status:number,body:Record<string,unknown>)=>new Response(JSON.stringify(body),{status,headers:{...cors(req),"Content-Type":"application/json"}});
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:cors(req)});
 if(req.method!=="POST")return reply(req,405,{error:"METHOD_NOT_ALLOWED"});
 const url=Deno.env.get("SUPABASE_URL"),anonKey=Deno.env.get("SUPABASE_ANON_KEY"),serviceKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),authHeader=req.headers.get("Authorization")||"";
 if(!url||!anonKey||!serviceKey||!authHeader.startsWith("Bearer "))return reply(req,401,{error:"AUTH_REQUIRED"});
 const auth=createClient(url,anonKey,{global:{headers:{Authorization:authHeader}},auth:{persistSession:false}});
 const admin=createClient(url,serviceKey,{auth:{persistSession:false}});
 const {data:authData,error:authError}=await auth.auth.getUser();
 if(authError||!authData.user)return reply(req,401,{error:"AUTH_REQUIRED"});
 const {data:control,error:controlError}=await admin.from("erp_platform_control").select("owner_user_id").eq("singleton",true).maybeSingle();
 if(controlError||!control?.owner_user_id)return reply(req,503,{error:"PLATFORM_OWNER_NOT_CONFIGURED"});
 const isOwner=authData.user.id===control.owner_user_id;
 let workspaceId="";
 if(isOwner){
   try{const b=await req.clone().json();workspaceId=String(b.workspace_id||"");}catch{return reply(req,400,{error:"INVALID_JSON"});}
   if(!workspaceId){
     const {data:w}=await admin.from("erp_workspaces").select("id").order("created_at",{ascending:true}).limit(1).maybeSingle();
     workspaceId=String(w?.id||"");
   }
 }else{
   const {data:access,error}=await admin.from("erp_user_access").select("workspace_id,role").eq("user_id",authData.user.id).maybeSingle();
   if(error||!access||access.role!=="admin")return reply(req,403,{error:"COMPANY_ADMIN_REQUIRED"});
   workspaceId=access.workspace_id;
 }
 if(!workspaceId)return reply(req,404,{error:"COMPANY_NOT_FOUND"});
 if(!isOwner){
   const {data:license,error}=await admin.from("erp_company_licenses").select("starts_at,expires_at,is_suspended,pos_limit").eq("workspace_id",workspaceId).maybeSingle();
   const now=Date.now(),active=!!license&&!license.is_suspended&&now>=Date.parse(license.starts_at)&&now<Date.parse(license.expires_at);
   if(error||!active)return reply(req,403,{error:"COMPANY_LICENSE_EXPIRED_OR_INACTIVE"});
 }
 let body:Record<string,unknown>;
 try{body=await req.json()}catch{return reply(req,400,{error:"INVALID_JSON"});}
 if(isOwner&&body.workspace_id&&String(body.workspace_id)!==workspaceId)return reply(req,400,{error:"WORKSPACE_CONTEXT_MISMATCH"});

 if(body.action==="list"){
   const [{data:points,error:pointsError},{data:license,error:licenseError}]=await Promise.all([
     admin.from("erp_pos_points").select("id,point_code,point_name,is_active,created_at").eq("workspace_id",workspaceId).order("point_code"),
     admin.from("erp_company_licenses").select("pos_limit").eq("workspace_id",workspaceId).maybeSingle(),
   ]);
   if(pointsError||licenseError)return reply(req,500,{error:"POS_POINT_LIST_FAILED"});
   const activeCount=(points||[]).filter(p=>p.is_active).length;
   return reply(req,200,{points:points||[],pos_limit:license?.pos_limit??0,active_count:activeCount,remaining:Math.max(0,(license?.pos_limit??0)-activeCount)});
 }
 if(body.action==="save"){
   const pointId=String(body.point_id||""),pointCode=String(body.point_code||"").trim(),pointName=String(body.point_name||"").trim(),isActive=body.is_active!==false;
   if(!pointCode||!pointName||pointCode.length>40||pointName.length>120)return reply(req,400,{error:"INVALID_POS_POINT_DATA"});
   const payload={workspace_id:workspaceId,point_code:pointCode,point_name:pointName,is_active:isActive,updated_at:new Date().toISOString()};
   const result=pointId
    ? await admin.from("erp_pos_points").update(payload).eq("id",pointId).eq("workspace_id",workspaceId)
    : await admin.from("erp_pos_points").insert(payload);
   if(result.error)return reply(req,409,{error:result.error.message});
   return reply(req,200,{success:true});
 }
 if(body.action==="delete"){
   const pointId=String(body.point_id||"");
   if(!pointId)return reply(req,400,{error:"POS_POINT_REQUIRED"});
   const {error}=await admin.from("erp_pos_points").delete().eq("id",pointId).eq("workspace_id",workspaceId);
   if(error)return reply(req,409,{error:error.message});
   return reply(req,200,{success:true});
 }
 return reply(req,400,{error:"UNSUPPORTED_ACTION"});
});
