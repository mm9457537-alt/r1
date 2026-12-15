import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';

const project = 'demo-p07-restaurant';
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const database = 'projects/' + project + '/databases/(default)';
const documents = 'http://127.0.0.1:8080/v1/' + database + '/documents';

async function request(url, { method = 'GET', token, body } = {}) {
  return fetch(url, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: 'Bearer ' + token } : {}),
    },
    body: JSON.stringify(body),
  });
}

async function signIn(username) {
  const response = await request(auth + '/accounts:signInWithPassword?key=demo', {
    method: 'POST',
    body: { email: username + '@example.test', password: 'CairoDemo2026!', returnSecureToken: true },
  });
  assert.equal(response.status, 200, 'Run node tool/seed_emulator.mjs first');
  return response.json();
}

const [customer, other, staff] = await Promise.all(['customer', 'customer2', 'staff'].map(signIn));
const fixtures = [];
const string = (input) => ({ stringValue: input });
const integer = (input) => ({ integerValue: String(input) });
const name = (doc) => database + '/documents/' + doc;

async function check(label, response, status) {
  assert.equal(response.status, status, label + ': ' + await response.text());
  console.log('PASS ' + label);
}

async function patch(label, doc, token, fields, status) {
  await check(label, await request(documents + '/' + doc, {
    method: 'PATCH', token, body: { fields },
  }), status);
}

async function commit(token, write) {
  return request(documents + ':commit', { method: 'POST', token, body: { writes: [write] } });
}

function timestamps(...fields) {
  return fields.map((fieldPath) => ({ fieldPath, setToServerValue: 'REQUEST_TIME' }));
}

const category = 'categories/rules-' + randomUUID();
const order = 'orders/rules-' + randomUUID();
fixtures.push(category, order);
try {
  await check('signed-out menu denied', await request(documents + '/categories'), 403);
  await check('signed-in menu allowed', await request(documents + '/categories', { token: customer.idToken }), 200);
  await check('missing order ID can be checked before checkout',
    await request(documents + '/' + order, { token: customer.idToken }), 404);
  await patch('customer cannot write a category', category, customer.idToken,
    { name: string('Rules check'), mealCount: integer(0) }, 403);
  await patch('staff can write a category', category, staff.idToken,
    { name: string('Rules check'), mealCount: integer(0) }, 200);
  await patch('customer cannot assign staff to self',
    'users/' + customer.localId + '?updateMask.fieldPaths=role', customer.idToken,
    { role: string('staff') }, 403);

  const checkout = {
    update: { name: name(order), fields: {
      customerUid: string(customer.localId),
      customerName: string('Rules test customer'),
      phone: string('01000000000'),
      address: string('10 Demo Street'),
      items: { arrayValue: { values: [{ mapValue: { fields: {
        name: string('Test meal'), quantity: integer(1), total: integer(14500),
        addOns: { arrayValue: {} },
      } } }] } },
      total: integer(14500),
      status: string('placed'),
      payment: string('cashOnDelivery'),
    } },
    updateTransforms: timestamps('createdAt', 'updatedAt'),
    currentDocument: { exists: false },
  };
  await check('customer can place own order', await commit(customer.idToken, checkout), 200);
  await check('customer can open own order',
    await request(documents + '/' + order, { token: customer.idToken }), 200);
  await check('other customer cannot open order',
    await request(documents + '/' + order, { token: other.idToken }), 403);
  await check('unfiltered customer order listing denied',
    await request(documents + '/orders', { token: customer.idToken }), 403);
  const history = await request(documents + ':runQuery', {
    method: 'POST', token: customer.idToken, body: { structuredQuery: {
      from: [{ collectionId: 'orders' }],
      where: { fieldFilter: { field: { fieldPath: 'customerUid' }, op: 'EQUAL', value: string(customer.localId) } },
      orderBy: [{ field: { fieldPath: 'createdAt' }, direction: 'DESCENDING' }],
    } },
  });
  assert.equal(history.status, 200, await history.clone().text());
  assert((await history.json()).some((entry) => entry.document?.name === name(order)));
  console.log('PASS owner-filtered order history');

  function statusWrite(status) {
    return {
      update: { name: name(order), fields: { status: string(status) } },
      updateMask: { fieldPaths: ['status'] },
      updateTransforms: timestamps('updatedAt'),
    };
  }
  await check('customer cannot update status',
    await commit(customer.idToken, statusWrite('preparing')), 403);
  await check('staff cannot skip order status',
    await commit(staff.idToken, statusWrite('delivered')), 403);
  for (const status of ['preparing', 'outForDelivery', 'delivered']) {
    await check('staff can advance to ' + status, await commit(staff.idToken, statusWrite(status)), 200);
  }
} finally {
  // Only remove the unique documents created by this run.
  for (const fixture of fixtures) {
    await request(documents + '/' + fixture, { method: 'DELETE', token: 'owner' });
  }
}
