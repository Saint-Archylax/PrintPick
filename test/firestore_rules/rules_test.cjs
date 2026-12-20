const assert = require('node:assert/strict');
const project = 'demo-printpick-phase4';
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8787', 'Use the local demo emulator command');
const root = `http://127.0.0.1:8787/v1/projects/${project}/databases/(default)/documents`;
const full = uid => `projects/${project}/databases/(default)/documents/users/${uid}`;
function token(uid, verified = true) {
  const now = Math.floor(Date.now() / 1000);
  const header = Buffer.from(JSON.stringify({alg:'none',typ:'JWT'})).toString('base64url');
  const payload = Buffer.from(JSON.stringify({iss:`https://securetoken.google.com/${project}`,aud:project,sub:uid,user_id:uid,iat:now,exp:now+3600,auth_time:now,email:`${uid}@example.invalid`,email_verified:verified,firebase:{sign_in_provider:'password',identities:{}}})).toString('base64url');
  return `${header}.${payload}.`;
}
const value = text => ({stringValue:text});
const fields = (uid,role='customer') => ({fullName:value('Test Fixture'),email:value(`${uid}@example.invalid`),role:value(role),photoUrl:value('')});
let passed = 0;
async function request(label, method, path, body, auth, expected) {
  const headers = {'Content-Type':'application/json'};
  if(auth) headers.Authorization = `Bearer ${auth}`;
  const response = await fetch(root+path,{method,headers,body:body ? JSON.stringify(body):undefined});
  const data = await response.json();
  assert.equal(response.status,expected,`${label}: ${JSON.stringify(data)}`);
  passed++; console.log(`PASS ${label}`);
  return data;
}
async function create(label, uid, role, auth, expected, extras={}) {
  return request(label,'POST',':commit',{writes:[{update:{name:full(uid),fields:{...fields(uid,role),...extras}},updateTransforms:[{fieldPath:'createdAt',setToServerValue:'REQUEST_TIME'}],currentDocument:{exists:false}}]},auth,expected);
}
(async () => {
  const a=token('alice'), b=token('bob'), o=token('shop');
  await create('unauthenticated creation denied','nobody','customer',null,403);
  await create('client owner creation denied','bob','owner',b,403);
  await create('another UID creation denied','bob','customer',a,403);
  await create('extra field creation denied','bob','customer',b,403,{admin:{booleanValue:true}});
  await create('wrong field type denied','bob','customer',b,403,{fullName:{integerValue:'1'}});
  await create('verified customer creation allowed','alice','customer',a,200);
  await request('unauthenticated read denied','GET','/users/alice',null,null,403);
  await request('own profile get allowed','GET','/users/alice',null,a,200);
  await request('other profile read denied','GET','/users/alice',null,b,403);
  await request('unverified profile read denied','GET','/users/alice',null,token('alice',false),403);
  await request('collection list denied','GET','/users',null,a,403);
  await request('customer promotion denied','PATCH','/users/alice?updateMask.fieldPaths=role',{fields:{role:value('owner')}},a,403);
  await request('name update allowed','PATCH','/users/alice?updateMask.fieldPaths=fullName',{fields:{fullName:value('Updated Test Name')}},a,200);
  await request('photo update allowed','PATCH','/users/alice?updateMask.fieldPaths=photoUrl',{fields:{photoUrl:value('https://example.invalid/test.png')}},a,200);
  await request('email mutation denied','PATCH','/users/alice?updateMask.fieldPaths=email',{fields:{email:value('changed@example.invalid')}},a,403);
  await request('creation timestamp mutation denied','PATCH','/users/alice?updateMask.fieldPaths=createdAt',{fields:{createdAt:{timestampValue:'2000-01-01T00:00:00Z'}}},a,403);
  await request('profile deletion denied','DELETE','/users/alice',null,a,403);
  await request('forged initial timestamp denied','PATCH','/users/bob',{fields:{...fields('bob'),createdAt:{timestampValue:'2000-01-01T00:00:00Z'}}},b,403);
  await request('trusted owner provisioning fixture','PATCH','/users/shop',{fields:{...fields('shop','owner'),createdAt:{timestampValue:'2000-01-01T00:00:00Z'}}},'owner',200);
  await request('owner gets own profile','GET','/users/shop',null,o,200);
  await request('owner gets customer by uid','GET','/users/alice',null,o,200);
  await request('unverified owner denied','GET','/users/alice',null,token('shop',false),403);
  await request('owner list denied','GET','/users',null,o,403);
  await request('owner cannot edit customer','PATCH','/users/alice?updateMask.fieldPaths=fullName',{fields:{fullName:value('Changed')}},o,403);
  await create('second customer','bob','customer',b,200);
  for (const status of ['Pending','Printing','Ready for Pickup','Picked Up']) {
    const path='/orders/'+status.replaceAll(' ','');
    const hide=path+'?updateMask.fieldPaths=customerHidden';
    const change={fields:{customerHidden:{booleanValue:true}}};
    await request('seed '+status,'PATCH',path,{fields:{
      customerUid:value('alice'),status:value(status),total:{integerValue:'40'},
      paymentStatus:value(status==='Picked Up'?'Paid at Shop':'Payment due at pickup')
    }},'owner',200);
    await request('foreign hide denied '+status,'PATCH',hide,change,b,403);
    await request('owner hide denied '+status,'PATCH',hide,change,o,403);
    await request('unverified hide denied '+status,'PATCH',hide,change,token('alice',false),403);
    await request('mixed update denied '+status,'PATCH',hide+'&updateMask.fieldPaths=total',
      {fields:{...change.fields,total:{integerValue:'1'}}},a,403);
    await request('false denied '+status,'PATCH',hide,{fields:{customerHidden:{booleanValue:false}}},a,403);
    await request('customer hide '+status,'PATCH',hide,change,a,status==='Picked Up'?200:403);
    if(status==='Picked Up'){
      await request('unhide denied','PATCH',hide,{fields:{}},a,403);
      const record=await request('owner retains hidden order','GET',path,null,o,200);
      assert.equal(record.fields.customerHidden.booleanValue,true);
      await request('foreign read denied','GET',path,null,b,403);
      await request('customer delete denied','DELETE',path,null,a,403);
      await request('owner delete denied','DELETE',path,null,o,403);
    }
  }
  const proof=value('https://res.cloudinary.com/axoafxtn/image/upload/v1/proof.png');
  const replacement=value('https://res.cloudinary.com/axoafxtn/image/upload/v1/replacement.png');
  const orderFields={
    customerUid:value('alice'),service:value('Document Printing'),filename:value('example.pdf'),
    file:{mapValue:{fields:{resourceType:value('raw'),type:value('upload'),publicId:value('example.pdf'),
      secureUrl:value('https://res.cloudinary.com/axoafxtn/raw/upload/v1/example.pdf')}}},
    format:value('pdf'),size:{integerValue:'20'},printingType:value('Black & White'),
    paperSize:value('A4'),quantity:{integerValue:'2'},pageCount:{integerValue:'3'},
    totalUnits:{integerValue:'6'},rate:{integerValue:'3'},total:{integerValue:'18'},
    instructions:value(''),pickupAt:{timestampValue:'2099-01-01T00:00:00Z'},status:value('Pending'),
    paymentMethod:value('Online Payment'),paymentProvider:value('MariBank'),
    proofUrl:proof,paymentStatus:value('Awaiting Verification')
  };
  const submit = (label,extra,code) => request(label,'POST',':commit',{writes:[{
    update:{name:root.split('/v1/')[1]+'/orders/online',fields:{...orderFields,...extra}},
    updateTransforms:[{fieldPath:'createdAt',setToServerValue:'REQUEST_TIME'}],
    currentDocument:{exists:false}
  }]},a,code);
  await submit('self verified creation denied',{paymentStatus:value('Paid Online')},403);
  await submit('foreign proof host denied',{proofUrl:value('https://example.invalid/proof.jpg')},403);
  await submit('unknown total online denied',{total:{nullValue:null},pageCount:{nullValue:null},totalUnits:{nullValue:null}},403);
  await submit('pending online accepted',{},200);
  const changeOnline=(label,auth,fields,code)=>request(label,'PATCH',
    '/orders/online?'+Object.keys(fields).map(key=>'updateMask.fieldPaths='+key).join('&'),{fields},auth,code);
  const verify={paymentStatus:value('Paid Online'),status:value('Printing')};
  const resend={proofUrl:replacement,paymentStatus:value('Awaiting Verification')};
  await changeOnline('customer cannot verify',a,verify,403);
  await changeOnline('cannot replace before request',a,resend,403);
  await changeOnline('printing requires verification',o,{status:value('Printing')},403);
  await changeOnline('owner requests proof',o,{paymentStatus:value('New Proof Required')},200);
  await changeOnline('cannot verify rejected proof',o,verify,403);
  await changeOnline('other customer denied',b,resend,403);
  await changeOnline('cannot change price',a,{...resend,total:{integerValue:'1'}},403);
  await changeOnline('cannot change customer',a,{...resend,customerUid:value('bob')},403);
  await changeOnline('unchanged proof denied',a,{...resend,proofUrl:proof},403);
  await changeOnline('resubmit proof',a,resend,200);
  const collect=(label,id,auth,fields,expected)=>request(label,'POST',':commit',{writes:[{
    update:{name:root.split('/v1/')[1]+'/orders/'+id,fields},
    updateMask:{fieldPaths:Object.keys(fields)},
    updateTransforms:[{fieldPath:'paidAt',setToServerValue:'REQUEST_TIME'}],
    currentDocument:{exists:true}
  }]},auth,expected);
  await changeOnline('missing payment time denied',o,verify,403);
  await changeOnline('backdating denied',o,{...verify,paidAt:{timestampValue:'2000-01-01T00:00:00Z'}},403);
  await collect('customer cannot verify with timestamp','online',a,verify,403);
  await collect('owner verifies and starts','online',o,verify,200);
  await collect('owner cannot restamp','online',o,{status:value('Ready for Pickup')},403);
  await request('cash fixture','PATCH','/orders/cash',{fields:{
    customerUid:value('alice'),status:value('Ready for Pickup'),paymentMethod:value('Pay at Shop'),
    paymentStatus:value('Payment due at pickup'),total:{integerValue:'30'}
  }},'owner',200);
  const cash={status:value('Picked Up'),paymentStatus:value('Paid at Shop')};
  await collect('customer cannot collect cash','cash',a,cash,403);
  await collect('owner collects once','cash',o,cash,200);
  await collect('cash already collected','cash',o,cash,403);
  await changeOnline('verified proof locked',a,resend,403);
  await changeOnline('ready online',o,{status:value('Ready for Pickup')},200);
  await changeOnline('second charge denied',o,{status:value('Picked Up'),paymentStatus:value('Paid at Shop')},403);
  await changeOnline('paid online at pickup',o,{status:value('Picked Up')},200);
  await request('owner cannot change own role','PATCH','/users/shop?updateMask.fieldPaths=role',{fields:{role:value('customer')}},o,403);
  await request('invalid order denied','PATCH','/orders/test',{fields:{customerUid:value('alice')}},a,403);
  await request('owner business writes also denied','PATCH','/inventory/test',{fields:{name:value('test')}},o,403);
  console.log(`RULES CHECKS PASSED: ${passed}`);
})().catch(error=>{console.error(error);process.exitCode=1;});
