
/* Wrap existing finance forms in a classic desktop-style frame.
   All saves, validation, posting and Supabase calls remain in the existing functions. */
(function(){
  function classicFrame(title, code, inner){
    return '<section class="gl-classic-screen gl-classic-finance">'+
      '<header class="gl-classic-head">'+
        '<div class="gl-classic-brand">أفق ERP <span>نظام تخطيط موارد المنشأة</span></div>'+
        '<div class="gl-classic-head-title">'+title+'</div>'+
        '<div class="gl-classic-head-meta"><span>الوحدة: النظام المالي</span><span>الشاشة: '+code+'</span><span>الاتجاه: عربي</span><span>حالة الاتصال: حسب حالة النظام</span></div>'+
      '</header>'+
      '<div class="gl-classic-toolbar">'+
        '<button type="button" onclick="classicFinanceNew()">جديد</button>'+
        '<button type="button" class="primary" onclick="classicFinanceSave()">حفظ</button>'+
        '<button type="button" onclick="window.print()">طباعة</button>'+
        '<button type="button" onclick="classicFinanceRefresh()">تحديث</button>'+
        '<button type="button" onclick="document.querySelector(\\'#view input:not([type=hidden]),#view select\\')?.focus()">تركيز</button>'+
      '</div>'+
      '<div class="gl-classic-work">'+
        '<aside class="gl-classic-side">'+
          '<button type="button" onclick="classicFinanceNew()">إضافة</button>'+
          '<button type="button" class="primary" onclick="classicFinanceSave()">حفظ</button>'+
          '<button type="button" onclick="window.print()">طباعة</button>'+
          '<button type="button" onclick="classicFinanceRefresh()">تحديث</button>'+
          '<button type="button" class="gl-classic-back" onclick="showPage(\\'home\\')">الرئيسية</button>'+
        '</aside>'+
        '<main class="gl-classic-content"><div class="gl-classic-screen-label">'+title+' <b>'+code+'</b></div>'+inner+'</main>'+
      '</div>'+
      '<footer class="gl-classic-foot"><span>النظام: أفق ERP</span><span>نمط الشاشة: كلاسيكي</span><span>حفظ البيانات: عبر وظائف النظام الحالية</span></footer>'+
    '</section>';
  }
  let classicCurrent = '';
  const originalOpeningPage = window.openingPage;
  const originalCashPage = window.cashPage;
  window.openingPage = function(){
    originalOpeningPage();
    classicCurrent='opening';
    const view=document.getElementById('view');
    if(view) view.innerHTML=classicFrame('شاشة الأرصدة الافتتاحية','GL-OPEN-001',view.innerHTML);
  };
  window.cashPage = function(type){
    originalCashPage(type);
    if(type==='payment'){
      classicCurrent='payments';
      const view=document.getElementById('view');
      if(view) view.innerHTML=classicFrame('شاشة سندات الصرف','GL-PAY-001',view.innerHTML);
    }
  };
  window.classicFinanceNew = function(){
    const root=document.getElementById('view'); if(!root)return;
    root.querySelectorAll('input,textarea').forEach(el=>{
      if(el.type==='date') el.value=new Date().toISOString().slice(0,10);
      else if(el.type==='number') el.value='0';
      else if(!el.readOnly) el.value='';
    });
    root.querySelectorAll('select').forEach(el=>{if(el.options.length)el.selectedIndex=0});
    const first=root.querySelector('input:not([type=hidden]),select');
    if(first)first.focus();
  };
  window.classicFinanceSave = function(){
    if(classicCurrent==='opening'){
      const btn=document.querySelector('#view button[onclick="addOpening()"]');
      if(btn){btn.click();return}
      if(typeof addOpening==='function'){addOpening();return}
    }
    if(classicCurrent==='payments' && typeof saveCash==='function'){saveCash('payment');return}
    alert('زر الحفظ غير متاح في هذه الشاشة.');
  };
  window.classicFinanceRefresh = function(){
    if(classicCurrent==='opening') showPage('opening');
    else if(classicCurrent==='payments') showPage('payments');
  };
})();
