import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
function reply(status:number,body:Record<string,unknown>){return new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}})}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply(405,{error:"METHOD_NOT_ALLOWED"});
 const url=Deno.env.get("SUPABASE_URL"),serviceKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),anonKey=Deno.env.get("SUPABASE_ANON_KEY"),authHeader=req.headers.get("Authorization");
 if(!url||!serviceKey||!anonKey||!authHeader)return reply(500,{error:"SERVER_CONFIGURATION_ERROR"});
 const callerClient=createClient(url,anonKey,{global:{headers:{Authorization:authHeader}},auth:{persistSession:false}});
 const admin=createClient(url,serviceKey,{auth:{persistSession:false}});
 const {data:authData,error:authError}=await callerClient.auth.getUser();
 if(authError||!authData.user)return reply(401,{error:"AUTH_REQUIRED"});
 const {count,error:countError}=await admin.from("sys_users").select("id",{count:"exact",head:true});
 if(countError)return reply(500,{error:"BOOTSTRAP_CHECK_FAILED"});
 if((count??0)>0)return reply(409,{error:"BOOTSTRAP_ALREADY_COMPLETED"});
 let body:{display_name?:string};try{body=await req.json()}catch{return reply(400,{error:"INVALID_JSON"})}
 const {data,error}=await admin.rpc("sys_bootstrap_first_admin",{p_auth_user_id:authData.user.id,p_display_name:String(body.display_name??"مدير النظام")});
 if(error)return reply(409,{error:error.message});
 return reply(200,{success:true,user_id:data});
});