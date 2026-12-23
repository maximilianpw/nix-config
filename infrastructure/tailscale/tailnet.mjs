import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { isDeepStrictEqual } from 'node:util';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';

const { applyEdits, modify, parse } = createRequire(import.meta.url)(process.env.JSONC_PARSER);
const inventory = JSON.parse(readFileSync(process.env.TAILNET_INVENTORY, 'utf8'));
const directory = resolve('infrastructure/tailscale');
const configFile = 'secrets/tailscale-config.yaml';
const secrets = resolve('secrets/tailscale.yaml');
const state = join(process.env.XDG_STATE_HOME || join(homedir(), '.local/state'), 'nix-config/tailscale');
const address = (name) => `tailscale_service.https["${name}"]`;
const serverAddresses = (name) => ['device_key', 'device_tags'].map((type) => `tailscale_${type}.server["${name}"]`);
const settingsAddress = 'tailscale_tailnet_settings.tailnet';
const dnsAddress = 'tailscale_dns_configuration.tailnet';
const emptyDns = { magic_dns: true, override_local_dns: false, search_paths: [], nameservers: [], split_dns: [] };
const settingNames = {
  aclsExternallyManagedOn: 'acls_externally_managed_on',
  aclsExternalLink: 'acls_external_link',
  devicesApprovalOn: 'devices_approval_on',
  devicesAutoUpdatesOn: 'devices_auto_updates_on',
  devicesKeyDurationDays: 'devices_key_duration_days',
  usersApprovalOn: 'users_approval_on',
  usersRoleAllowedToJoinExternalTailnets: 'users_role_allowed_to_join_external_tailnet',
  networkFlowLoggingOn: 'network_flow_logging_on',
  postureIdentityCollectionOn: 'posture_identity_collection_on',
  httpsEnabled: 'https_enabled',
  routeSelection: 'route_selection',
};

function decrypt(file) {
  try {
    return JSON.parse(
      execFileSync('sops', ['decrypt', '--output-type', 'json', file], { stdio: ['ignore', 'pipe', 'pipe'] }),
    );
  } catch {
    throw new Error(`Cannot decrypt ${file} with SOPS`);
  }
}

// SOPS leaves mapping keys and YAML comments visible. Keep both documents as strings.
function saveConfig(config) {
  const encrypted = execFileSync(
    'sops',
    ['encrypt', '--filename-override', configFile, '--input-type', 'json', '--output-type', 'yaml'],
    {
      input: JSON.stringify(config),
      stdio: ['pipe', 'pipe', 'pipe'],
    },
  );
  const temp = `secrets/.tailscale-config-${process.pid}.yaml`;
  writeFileSync(temp, encrypted, { flag: 'wx', mode: 0o600 });
  if (!isDeepStrictEqual(decrypt(temp), config)) throw new Error('Failed to verify encrypted configuration');
  renameSync(temp, configFile);
}

function credentials() {
  const values = decrypt(secrets);
  const keys = ['TAILSCALE_OAUTH_CLIENT_ID', 'TAILSCALE_OAUTH_CLIENT_SECRET'];
  for (const key of keys) {
    if (typeof values[key] !== 'string' || !values[key].trim())
      throw new Error(`Missing ${key} in ${secrets}`);
  }
  return Object.fromEntries(keys.map((key) => [key, values[key]]));
}

async function connect({ TAILSCALE_OAUTH_CLIENT_ID, TAILSCALE_OAUTH_CLIENT_SECRET }) {
  const [, base] = readFileSync(join(directory, 'main.tf'), 'utf8').match(/base_url\s*=\s*"([^"]+)"/);
  async function request(path, options) {
    const response = await fetch(`${base}/api/v2/${path}`, { ...options, signal: AbortSignal.timeout(30_000) });
    if (!response.ok) throw new Error(`Tailscale API returned ${response.status}. Check the OAuth scopes in README.md.`);
    return response.json();
  }
  const { access_token: token } = await request('oauth/token', {
    method: 'POST',
    body: new URLSearchParams({
      client_id: TAILSCALE_OAUTH_CLIENT_ID,
      client_secret: TAILSCALE_OAUTH_CLIENT_SECRET,
    }),
  });
  return (path, body) =>
    request(path, {
      method: body ? 'POST' : 'GET',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: body && JSON.stringify(body),
    });
}

// The API omits settings the credential cannot read, and the provider records those as
// false. Declaring them would turn the real setting off, so leave them unmanaged.
function readableSettings(current) {
  const settings = {};
  for (const [name, attribute] of Object.entries(settingNames)) {
    if (current[name] === undefined) console.log(`Leaving ${attribute} unmanaged: not readable`);
    else if (current[name] !== '') settings[attribute] = current[name];
  }
  return settings;
}

function addRoamAccess(source, roamUser) {
  const errors = [];
  const original = parse(source, errors, { allowTrailingComma: true });
  if (errors.length || !original || Array.isArray(original) || typeof original !== 'object')
    throw new Error('Cannot edit invalid HuJSON policy');
  const name = 'svc:roam';
  if (original.autoApprovers?.services?.[name] || original.grants?.some((g) => g.dst?.includes(name)))
    throw new Error('Roam already has policy entries. Review them before editing.');
  if (!Object.hasOwn(original.tagOwners || {}, 'tag:homelab'))
    throw new Error('The imported policy does not declare tag:homelab');
  const grant = { src: [roamUser], dst: [name], ip: ['tcp:443'] };
  const expected = structuredClone(original);
  (expected.grants ??= []).push(grant);
  ((expected.autoApprovers ??= {}).services ??= {})[name] = ['tag:homelab'];
  const options = { formattingOptions: { insertSpaces: false, tabSize: 4, eol: '\n' } };
  const edit = (text, path, value) => applyEdits(text, modify(text, path, value, options));
  const result = edit(
    edit(source, ['grants', -1], grant),
    ['autoApprovers', 'services', name],
    ['tag:homelab'],
  );
  const updated = parse(result, errors, { allowTrailingComma: true });
  if (errors.length || JSON.stringify(updated) !== JSON.stringify(expected))
    throw new Error('Policy edit changed unrelated entries');
  return result;
}

async function main(action, server, nodeId) {
  const actions = ['import', 'plan', 'apply', 'add-server', 'auth-key', 'stage-roam', 'grant-roam', 'validate'];
  if (!actions.includes(action) || (action === 'add-server' && !(server && nodeId)))
    throw new Error(
      'Usage: nix run .#tailnet -- import|plan|add-server NAME NODE_ID|auth-key|stage-roam|grant-roam|apply|validate|test',
    );
  if (!existsSync(join(directory, 'main.tf'))) throw new Error('Run from the nix-config root');
  process.umask(0o077);
  mkdirSync(state, { recursive: true, mode: 0o700 });
  const env = {
    ...Object.fromEntries(
      Object.entries(process.env).filter(
        ([key]) =>
          !/^(TF_CLI_ARGS|TF_LOG|TF_WORKSPACE|TF_VAR_|TAILSCALE_|OAUTH_CLIENT_|IDENTITY_TOKEN)/.test(key),
      ),
    ),
    TF_DATA_DIR: join(state, 'data'),
  };
  function tofu(args, capture = false) {
    return execFileSync('tofu', args, {
      cwd: directory,
      env,
      encoding: 'utf8',
      stdio: capture ? ['ignore', 'pipe', 'pipe'] : 'inherit',
    });
  }
  // Marking imported ACL and service attributes sensitive would itself plan updates.
  // Show only the actions here. The interactive apply still presents the full diff.
  function plan() {
    let output;
    let clean = true;
    try {
      output = tofu(['plan', '-json', '-input=false', '-detailed-exitcode'], true);
    } catch (error) {
      if (error.status !== 2) throw new Error('OpenTofu plan failed. Check credentials and policy syntax.');
      output = error.stdout;
      clean = false;
    }
    for (const line of output.trim().split('\n')) {
      const event = JSON.parse(line);
      if (event.type === 'planned_change') console.log(event.change.action, event.change.resource.addr);
      if (event.type === 'change_summary') console.log(event['@message']);
    }
    return clean;
  }
  function requireCleanPlan() {
    if (!plan()) throw new Error('Existing plan is not clean. Review the changes above.');
  }
  tofu([
    'init',
    '-input=false',
    '-lockfile=readonly',
    '-backend-config=path=' + join(state, 'terraform.tfstate'),
  ]);
  if (action === 'validate') return tofu(['validate']);
  if (!existsSync(secrets)) throw new Error('Create secrets/tailscale.yaml with SOPS first');
  const config = decrypt(configFile);
  for (const key of ['tailnet', 'roamUser']) {
    if (typeof config[key] !== 'string' || !config[key].trim())
      throw new Error(`Missing ${key} in ${configFile}`);
  }
  const hasConfig = Object.hasOwn(config, 'policy');
  if (hasConfig !== Object.hasOwn(config, 'services') || (hasConfig && (!config.policy || !config.services)))
    throw new Error('Incomplete encrypted policy or services');
  const active = Object.keys(inventory).filter((name) => !inventory[name].provisionOnly);
  const services = hasConfig
    ? JSON.parse(config.services)
    : Object.fromEntries(active.map((name) => [name, {}]));
  for (const name of Object.keys(services)) {
    if (!Object.hasOwn(inventory, name)) throw new Error(`Service outside Nix inventory: ${name}`);
  }
  for (const name of active) {
    if (!Object.hasOwn(services, name)) throw new Error(`Missing active service: ${name}`);
  }

  const oauth = credentials();
  const tailnetPath = `tailnet/${encodeURIComponent(config.tailnet)}`;
  if (action === 'auth-key') {
    const api = await connect(oauth);
    const create = { reusable: false, ephemeral: false, preauthorized: true, tags: ['tag:homelab'] };
    const { key } = await api(`${tailnetPath}/keys`, {
      capabilities: { devices: { create } },
      expirySeconds: 3600,
    });
    console.error('Single-use key for one tag:homelab server. It expires in one hour.');
    return console.log(key);
  }
  const servers = JSON.parse(config.servers ?? '{}');

  Object.assign(env, oauth, {
    TF_VAR_tailnet: config.tailnet,
    TF_VAR_policy: config.policy ?? '{}',
    TF_VAR_services: JSON.stringify(services),
    TF_VAR_settings: config.settings ?? '{}',
    TF_VAR_dns: config.dns ?? JSON.stringify(emptyDns),
    TF_VAR_servers: JSON.stringify(servers),
  });
  // State includes the complete policy. Keep it outside the checkout and Nix store.
  const stateExists = existsSync(join(state, 'terraform.tfstate'));
  const managed = new Set(stateExists ? tofu(['state', 'list'], true).trim().split('\n') : []);
  const adopt = (resource, id) => {
    if (!managed.has(resource)) tofu(['import', '-input=false', resource, id]);
  };
  if (action === 'import') {
    adopt('tailscale_acl.policy', 'acl');
    for (const name of Object.keys(services)) adopt(address(name), name);
    adopt(settingsAddress, 'tailnet_settings');
    adopt(dnsAddress, 'dns_configuration');
    const saved = { ...config };
    const resources = tofu(['show', '-json'], true);
    const values = Object.fromEntries(
      JSON.parse(resources).values.root_module.resources.map((r) => [r.address, r.values]),
    );
    if (!hasConfig) {
      for (const name of Object.keys(services)) {
        const current = values[address(name)];
        if (current.name !== name || current.ports.join() !== 'tcp:443')
          throw new Error(`Unexpected service name or ports for ${name}. Review before adoption.`);
        services[name] = { comment: current.comment, tags: current.tags };
      }
      config.policy = values['tailscale_acl.policy'].acl;
      config.services = JSON.stringify(services, null, 2);
      env.TF_VAR_policy = config.policy;
      env.TF_VAR_services = config.services;
    }
    if (!config.settings) {
      const api = await connect(oauth);
      config.settings = JSON.stringify(readableSettings(await api(`${tailnetPath}/settings`)), null, 2);
      env.TF_VAR_settings = config.settings;
    }
    if (!config.dns) {
      const { id: _, ...dns } = values[dnsAddress];
      config.dns = JSON.stringify(dns, null, 2);
      env.TF_VAR_dns = config.dns;
    }
    requireCleanPlan();
    if (!isDeepStrictEqual(config, saved)) saveConfig(config);
    return;
  }

  // Without imported DNS, an apply would replace the live configuration with an empty one.
  const required = ['tailscale_acl.policy', settingsAddress, dnsAddress, ...active.map(address)];
  if (!required.every((resource) => managed.has(resource)) || !hasConfig || !config.settings || !config.dns)
    throw new Error('Import the existing policy, named services, settings and DNS first');
  if (action === 'add-server') {
    const api = await connect(oauth);
    const device = await api(`device/${encodeURIComponent(nodeId)}`);
    if (device.hostname !== server || device.nodeId !== nodeId)
      throw new Error(`${nodeId} is not the node ID of ${server}`);
    if (!device.tags?.length) throw new Error(`${server} has no tags. Personal devices keep their key expiry.`);
    servers[server] = { node_id: nodeId, tags: device.tags, key_expiry_disabled: device.keyExpiryDisabled };
    env.TF_VAR_servers = JSON.stringify(servers);
    // A rebuilt server has a new node ID. Forget the old one instead of changing it.
    const known = serverAddresses(server).filter((resource) => managed.delete(resource));
    if (known.length) tofu(['state', 'rm', ...known]);
    for (const resource of serverAddresses(server)) adopt(resource, nodeId);
    requireCleanPlan();
    config.servers = JSON.stringify(servers, null, 2);
    return saveConfig(config);
  }
  if (action === 'plan') return plan();
  if (action === 'apply') return tofu(['apply']);
  requireCleanPlan();
  if (action === 'stage-roam') {
    if (!inventory['svc:roam']?.provisionOnly || services['svc:roam']) throw new Error('Roam is not pending');
    services['svc:roam'] = { comment: 'Pi Roam', tags: [] };
    config.services = JSON.stringify(services, null, 2);
  } else {
    if (!managed.has(address('svc:roam'))) throw new Error('Provision svc:roam first');
    config.policy = addRoamAccess(config.policy, config.roamUser);
  }
  saveConfig(config);
  console.log('Review the SOPS changes privately and run nix run .#tailnet -- plan');
}

try {
  await main(...process.argv.slice(2));
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
