const project = 'demo-p07-restaurant';
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const firestore = 'http://127.0.0.1:8080/v1/projects/' + project + '/databases/(default)/documents';
const password = 'CairoDemo2026!';

async function request(url, method, body, token) {
  const response = await fetch(url, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: 'Bearer ' + token } : {}),
    },
    body: JSON.stringify(body),
  });
  const result = await response.json();
  if (!response.ok) throw new Error(result.error?.message ?? 'HTTP ' + response.status);
  return result;
}

function value(input) {
  if (typeof input === 'string') return { stringValue: input };
  if (typeof input === 'number') return { integerValue: String(input) };
  if (typeof input === 'boolean') return { booleanValue: input };
  if (Array.isArray(input)) return { arrayValue: { values: input.map(value) } };
  return { mapValue: { fields: fields(input) } };
}

function fields(input) {
  return Object.fromEntries(Object.entries(input).map(([key, item]) => [key, value(item)]));
}

async function write(path, data) {
  return request(firestore + '/' + path, 'PATCH', { fields: fields(data) }, 'owner');
}

async function account(role, label, username) {
  const email = username + '@example.test';
  const data = { email, password, returnSecureToken: true };
  let result;
  try {
    result = await request(auth + '/accounts:signUp?key=demo', 'POST', data);
  } catch (error) {
    if (error.message !== 'EMAIL_EXISTS') throw error;
    result = await request(auth + '/accounts:signInWithPassword?key=demo', 'POST', data);
  }
  await write('users/' + result.localId, { name: label, email, role });
}

await account('staff', 'Restaurant staff', 'staff');
await account('customer', 'Mariam Adel', 'customer');
await account('customer', 'Omar Sami', 'customer2');

const meal = (categoryId, name, description, price, addOns = []) => ({
  categoryId, name, description, price, available: true, addOns,
});

const sample = [
  ['categories/mains', { name: 'Main plates', mealCount: 2 }],
  ['categories/sides', { name: 'Sides', mealCount: 1 }],
  ['categories/drinks', { name: 'Drinks', mealCount: 1 }],
  ['meals/kofta', meal('mains', 'Charcoal Kofta', 'Grilled kofta, baladi bread and a fresh herb salad.', 14500,
    [{ name: 'Extra tahini', price: 1000 }, { name: 'Spiced potatoes', price: 2500 }])],
  ['meals/koshari', meal('mains', 'Cairo Koshari', 'Rice, lentils, macaroni, crispy onions and tomato sauce.', 8500,
    [{ name: 'Extra crispy onions', price: 800 }])],
  ['meals/potatoes', meal('sides', 'Spiced Potatoes', 'Crisp potatoes with cumin, garlic and lemon.', 4500)],
  ['meals/hibiscus', meal('drinks', 'Iced Hibiscus', 'Cold karkadeh with a bright, tart finish.', 3500)],
];

const menu = await request(firestore + '/categories?pageSize=1', 'GET', undefined, 'owner');
if (!menu.documents?.length) {
  const prefix = 'projects/' + project + '/databases/(default)/documents/';
  await request(firestore + ':commit', 'POST', {
    writes: sample.map(([path, data]) => ({
      update: { name: prefix + path, fields: fields(data) },
      currentDocument: { exists: false },
    })),
  }, 'owner');
}
console.log('Demo accounts and Cairo Table sample menu are ready.');
