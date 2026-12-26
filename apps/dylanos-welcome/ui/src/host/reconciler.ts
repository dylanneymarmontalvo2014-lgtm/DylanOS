// Reconciliador de React hacia el árbol nativo de DylanOS (como React Native).
import Reconciler from 'react-reconciler'
import { DefaultEventPriority } from 'react-reconciler/constants.js'
import { createContext, type ReactNode } from 'react'
import { nativeHost as host } from './native'

interface Instance {
  id: number
}

const ROOT_ID = 1
let nextId = ROOT_ID + 1
const handlers = new Map<number, Record<string, (ev: any) => unknown>>()
let currentPriority: number = DefaultEventPriority

function split(props: Record<string, any>) {
  const plain: Record<string, any> = {}
  const fns: Record<string, (ev: any) => unknown> = {}
  for (const k in props) {
    if (k === 'children' || k === 'key' || k === 'ref') continue
    const v = props[k]
    if (typeof v === 'function') fns[k] = v
    else if (v !== undefined) plain[k] = v
  }
  return { plain, fns }
}

function same(a: unknown, b: unknown) {
  if (a === b) return true
  if (typeof a === 'object' && typeof b === 'object' && a && b) return JSON.stringify(a) === JSON.stringify(b)
  return false
}

const config: any = {
  supportsMutation: true,
  supportsPersistence: false,
  supportsHydration: false,
  isPrimaryRenderer: true,
  noTimeout: -1,
  scheduleTimeout: (fn: () => void, ms: number) => setTimeout(fn, ms),
  cancelTimeout: (id: number) => clearTimeout(id),
  supportsMicrotasks: true,
  scheduleMicrotask: (fn: () => void) => Promise.resolve().then(fn),

  createInstance(type: string, props: Record<string, any>): Instance {
    const id = nextId++
    const { plain, fns } = split(props)
    handlers.set(id, fns)
    host.create(id, type, plain, Object.keys(fns))
    return { id }
  },
  createTextInstance(): Instance {
    // El texto siempre viaja en la prop `text` de <Text>; un texto suelto es un error de uso.
    host.log('Aviso: texto suelto fuera de <Text> ignorado')
    return { id: 0 }
  },
  appendInitialChild(parent: Instance, child: Instance) {
    if (child.id) host.append(parent.id, child.id)
  },
  appendChild(parent: Instance, child: Instance) {
    if (child.id) host.append(parent.id, child.id)
  },
  appendChildToContainer(_c: Instance, child: Instance) {
    if (child.id) host.append(ROOT_ID, child.id)
  },
  insertBefore(parent: Instance, child: Instance, before: Instance) {
    if (child.id) host.insertBefore(parent.id, child.id, before.id)
  },
  insertInContainerBefore(_c: Instance, child: Instance, before: Instance) {
    if (child.id) host.insertBefore(ROOT_ID, child.id, before.id)
  },
  removeChild(parent: Instance, child: Instance) {
    if (child.id) host.remove(parent.id, child.id)
  },
  removeChildFromContainer(_c: Instance, child: Instance) {
    if (child.id) host.remove(ROOT_ID, child.id)
  },
  detachDeletedInstance(inst: Instance) {
    if (inst.id) {
      handlers.delete(inst.id)
      host.dispose(inst.id)
    }
  },
  commitUpdate(inst: Instance, _type: string, oldProps: Record<string, any>, newProps: Record<string, any>) {
    const { plain: np, fns } = split(newProps)
    const { plain: op } = split(oldProps)
    const changed: Record<string, any> = {}
    let any = false
    for (const k in np) if (!same(np[k], op[k])) { changed[k] = np[k]; any = true }
    for (const k in op) if (!(k in np)) { changed[k] = null; any = true }
    handlers.set(inst.id, fns)
    host.setProps(inst.id, any ? changed : {}, Object.keys(fns))
  },
  commitTextUpdate() {},
  finalizeInitialChildren: () => false,
  prepareForCommit: () => null,
  resetAfterCommit: () => host.commit(),
  getRootHostContext: () => ({}),
  getChildHostContext: (ctx: unknown) => ctx,
  shouldSetTextContent: () => false,
  getPublicInstance: (i: Instance) => i,
  clearContainer() {},
  preparePortalMount() {},
  getCurrentUpdatePriority: () => currentPriority,
  setCurrentUpdatePriority(p: number) { currentPriority = p },
  resolveUpdatePriority: () => currentPriority || DefaultEventPriority,
  getInstanceFromNode: () => null,
  beforeActiveInstanceBlur() {},
  afterActiveInstanceBlur() {},
  prepareScopeUpdate() {},
  getInstanceFromScope: () => null,
  shouldAttemptEagerTransition: () => false,
  trackSchedulerEvent() {},
  resolveEventType: () => null,
  resolveEventTimeStamp: () => 0,
  requestPostPaintCallback() {},
  maySuspendCommit: () => false,
  preloadInstance: () => true,
  startSuspendingCommit() {},
  suspendInstance() {},
  waitForCommitToBeReady: () => null,
  NotPendingTransition: null,
  HostTransitionContext: createContext(null),
  resetFormInstance() {},
}

const reconciler = Reconciler(config)

/** Los eventos nativos llegan aquí; devuelve true si el manejador consumió el evento. */
;(globalThis as any).__dispatch = (id: number, name: string, ev: any): boolean => {
  const fn = handlers.get(id)?.[name]
  if (!fn) return false
  let result: unknown
  reconciler.batchedUpdates(() => {
    result = fn(ev)
  }, undefined)
  return result === true
}

export function render(element: ReactNode) {
  host.create(ROOT_ID, 'box', { dir: 'column', align: 'stretch' }, [])
  host.setRoot(ROOT_ID)
  const container = reconciler.createContainer(
    { id: ROOT_ID }, 1, null, false, null, 'dylanos', console.error, console.error, console.error, () => {}, null,
  )
  reconciler.updateContainer(element, container, null, () => {})
}
