import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const cors=(req:Request)=>({
 "Access-Control-Allow-Origin":"https://ofuq-erp.onrender.com",
 "Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info",
 "Access-Control-Allow-Methods":"POST, OPTIONS",
 "Vary":"Origin"
});
const reply=(req:Request,status:number,body:Record<string,unknown>)=>
 new Response(JSON.stringify(body),{status,headers:{...cors(req),"Content-Type":"application/json","Cache-Control":"no-store"}});
const hex=(bytes:Uint8Array)=>Array.from(bytes,b=>b.toString(16).padStart(2,"0")).join("");
const randomToken=()=>{const b=new Uint8Array(32);crypto.getRandomValues(b);return hex(b)};
const hash=async(value:string)=>hex(new Uint8Array(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(value))));

Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:cors(req)});
 if(req.method!=="POST")return reply(req,405,{error:"METHOD_NOT_ALLOWED"});
 const url=Deno.env.get("SUPABASE_URL"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),anon=Deno.env.get("SUPABASE_ANON_KEY");
 if(!url||!service||!anon)return reply(req,503,{error:"SERVER_NOT_CONFIGURED"});
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 let body:Record<string,unknown>;
 try{body=await req.json()}catch{return reply(req,400,{error:"INVALID_JSON"})}

 if(body.action==="issue"){
  const authHeader=req.headers.get("Authorization")||"";
  if(!authHeader.startsWith("Bearer "))return reply(req,401,{error:"AUTH_REQUIRED"});
  const auth=createClient(url,anon,{global:{headers:{Authorization:authHeader}},auth:{persistSession:false,autoRefreshToken:false}});
  const {data:userData,error:userError}=await auth.auth.getUser();
  if(userError||!userData.user)return reply(req,401,{error:"AUTH_REQUIRED"});
  const {data:owner,error:ownerError}=await admin.from("erp_platform_control").select("owner_user_id").eq("singleton",true).maybeSingle();
  if(ownerError||!owner?.owner_user_id)return reply(req,503,{error:"OWNER_NOT_CONFIGURED"});
  if(userData.user.id!==owner.owner_user_id)return reply(req,403,{error:"OWNER_ONLY"});
  const token=randomToken(),tokenHash=await hash(token),expires=new Date(Date.now()+7*24*60*60*1000).toISOString();
  const {error}=await admin.from("erp_visitor_links").insert({token_hash:tokenHash,expires_at:expires});
  if(error)return reply(req,500,{error:"LINK_CREATE_FAILED"});
  return reply(req,200,{success:true,url:"https://ofuq-erp.onrender.com/visitor.html?t="+token,expires_at:expires});
 }

 if(body.action==="claim"){
  const token=String(body.token||"");
  const claimSecret=String(body.claim_secret||"");
  if(!/^[a-f0-9]{64}$/.test(token)|| (claimSecret&&!/^[a-f0-9]{64}$/.test(claimSecret)))return reply(req,400,{error:"INVALID_LINK"});
  const tokenHash=await hash(token),now=new Date().toISOString();
  if(claimSecret){
   const claimHash=await hash(claimSecret);
   const {data,error}=await admin.from("erp_visitor_links").select("expires_at,claimed_at,revoked_at")
    .eq("token_hash",tokenHash).eq("claim_hash",claimHash).not("claimed_at","is",null).is("revoked_at",null).gt("expires_at",now).maybeSingle();
   if(error||!data)return reply(req,410,{error:"LINK_EXPIRED"});
   return reply(req,200,{success:true,claim_secret:claimSecret,server_now:now,expires_at:data.expires_at});
  }
  const secret=randomToken(),claimHash=await hash(secret),expires=new Date(Date.now()+10_000).toISOString();
  const {data,error}=await admin.from("erp_visitor_links").update({claim_hash:claimHash,claimed_at:now,expires_at:expires})
   .eq("token_hash",tokenHash).is("claimed_at",null).is("revoked_at",null).gt("expires_at",now)
   .select("expires_at").maybeSingle();
  if(error||!data)return reply(req,410,{error:"LINK_USED_OR_EXPIRED"});
  return reply(req,200,{success:true,claim_secret:secret,server_now:now,expires_at:data.expires_at});
 }
 return reply(req,400,{error:"UNSUPPORTED_ACTION"});
});
