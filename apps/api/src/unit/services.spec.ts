/**
 * Service-level rules with a scripted transaction.
 *
 * The database suite proves the SQL and RLS; this proves the decisions layered on
 * top — pagination bounds, the consent gate, "duplicate phone is a warning, not a
 * block", stage history only on a real stage change, and refusals that must never
 * leak another unit's rows.
 */
import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { RequestUser } from '../db/db.service';
import { ConvertsService } from '../converts/converts.service';
import { MembersService } from '../members/members.service';
import { OrgUnitsService } from '../org-units/org-units.service';
import { UsersService } from '../users/users.service';

class FakeTx {
  constructor(
    private readonly responder: (sql: string, params: unknown[]) => unknown[],
  ) {}

  async query<T = any>(
    sql: string,
    params: unknown[] = [],
  ): Promise<{ rows: T[] }> {
    return {
      rows: this.responder(sql.replace(/\s+/g, ' ').trim(), params) as T[],
    };
  }
}

function dbFor(responder: (sql: string, params: unknown[]) => unknown[]) {
  const calls: Array<{ sql: string; params: unknown[] }> = [];
  const db = {
    asUser: (_id: string, fn: (c: FakeTx) => Promise<unknown>) =>
      fn(
        new FakeTx((sql, params) => {
          calls.push({ sql, params });
          return responder(sql, params);
        }),
      ),
    calls,
  };
  return db as any;
}

const USER: RequestUser = {
  id: '11111111-1111-4111-8111-111111111111',
  role: 'PARISH_PASTOR_ADMIN',
  orgUnitId: '22222222-2222-4222-8222-222222222222',
};
const ADMIN: RequestUser = {
  id: '33333333-3333-4333-8333-333333333333',
  role: 'ADMIN',
  orgUnitId: null,
};

// ---------------------------------------------------------------- converts

describe('ConvertsService', () => {
  const consentDto = (over: Record<string, unknown> = {}) =>
    ({
      fullName: 'Grace Adeyemi',
      consentGiven: true,
      ownerOrgUnitId: USER.orgUnitId,
      ...over,
    }) as any;

  it('refuses to store a person without consent', async () => {
    // The DTO validator also blocks this; the service must not rely on the edge.
    const service = new ConvertsService(dbFor(() => []));
    await expect(
      service.create(USER, consentDto({ consentGiven: false })),
    ).rejects.toThrow(/consent/i);
  });

  it('clamps page size to at most 200 rows', async () => {
    const db = dbFor((sql) => {
      if (/count\(\*\)/.test(sql)) return [{ count: '0' }];
      return [];
    });
    const service = new ConvertsService(db);

    await service.list(USER, { pageSize: 10_000, page: 1 } as any);

    // $4 is the status array and $5 the limit, since the erasure fix (D-73).
    const select = db.calls.find((c: any) => /LIMIT \$5/.test(c.sql))!;
    expect(select.params[4]).toBe(200);
  });

  it('a list omits erased records but keeps consent-withdrawn ones', async () => {
    // The defect this pins down: converts erased to status 'removed' still appeared
    // in the list, so a worker who removed a record saw it again and concluded the
    // removal had failed (COMPLIANCE.md §2, found at the Phase 8 close).
    const db = dbFor((sql) =>
      /count\(\*\)/.test(sql) ? [{ count: '0' }] : [],
    );
    const service = new ConvertsService(db);

    await service.list(USER, {} as any);

    const select = db.calls.find((c: any) => /LIMIT \$5/.test(c.sql))!;
    expect(select.params[3]).toEqual(['active', 'inactive']);
    expect(select.params[3]).not.toContain('removed');
  });

  it('the total is filtered exactly like the page, or it contradicts it', async () => {
    const db = dbFor((sql) =>
      /count\(\*\)/.test(sql) ? [{ count: '0' }] : [],
    );
    const service = new ConvertsService(db);

    await service.list(USER, {} as any);

    const select = db.calls.find((c: any) => /LIMIT \$5/.test(c.sql))!;
    const count = db.calls.find((c: any) => /count\(\*\)/.test(c.sql))!;
    expect(count.params[3]).toEqual(select.params[3]);
  });

  it('a caller may ask for removed records by name', async () => {
    const db = dbFor((sql) =>
      /count\(\*\)/.test(sql) ? [{ count: '0' }] : [],
    );
    const service = new ConvertsService(db);

    await service.list(USER, { status: 'removed' } as any);

    const select = db.calls.find((c: any) => /LIMIT \$5/.test(c.sql))!;
    expect(select.params[3]).toEqual(['removed']);
  });

  it('treats a negative or zero page as page 1', async () => {
    const db = dbFor((sql) =>
      /count\(\*\)/.test(sql) ? [{ count: '0' }] : [],
    );
    const service = new ConvertsService(db);

    const result: any = await service.list(USER, {
      page: -5,
      pageSize: 25,
    } as any);

    expect(result.page).toBe(1);
    expect(result.pageSize).toBe(25);
  });

  it("a read outside the subtree is a 404, never a 200 with someone else's row", async () => {
    const service = new ConvertsService(dbFor(() => []));
    await expect(service.get(USER, 'c-1')).rejects.toThrow(NotFoundException);
  });

  it('updates a convert in one statement that returns the joined row', async () => {
    // The UPDATE reads back in the same statement: nesting asUser() would open a
    // second connection that cannot see this transaction's uncommitted row.
    // Phase 4.2 added a pre-image SELECT before it (the conflict audit needs the
    // values being overwritten), so the update itself is still one statement.
    const db = dbFor((sql) => {
      if (
        /^SELECT \*, version FROM converts WHERE id = \$1$/.test(sql.trim())
      ) {
        return [{ id: 'c-1', version: 3, stage: 'New Convert' }];
      }
      return /UPDATE converts/.test(sql)
        ? [{ id: 'c-1', stage: 'Baptised' }]
        : [];
    });
    const service = new ConvertsService(db);

    const updated: any = await service.update(USER, 'c-1', {
      stage: 'Baptised',
    } as any);

    expect(updated.id).toBe('c-1');
    expect(db.calls).toHaveLength(2);
    expect(db.calls[0].sql).toMatch(/SELECT \*, version FROM converts/);
    expect(db.calls[1].sql).toMatch(/WITH updated AS/);
    expect(db.calls[1].params).toContain('Baptised');
  });

  it('an update that matches no visible row is a 403 (outside your scope)', async () => {
    const service = new ConvertsService(dbFor(() => []));
    await expect(
      service.update(USER, 'c-1', { notes: 'x' } as any),
    ).rejects.toThrow(ForbiddenException);
  });

  it('an Admin may edit anything; a leader only what RLS shows them', async () => {
    const db = dbFor((sql) =>
      /UPDATE converts/.test(sql) ? [{ id: 'c-9' }] : [],
    );
    const service = new ConvertsService(db);

    await service.update(ADMIN, 'c-9', { notes: 'ok' } as any);

    // the WHERE clause is the boundary: RLS applies it to non-Admins
    expect(db.calls[0].sql).toContain('WHERE id = $1');
  });

  it('only a "Planted in Parish" convert can become a member', async () => {
    const db = dbFor(() => [
      { id: 'c-1', stage: 'New Convert', status: 'active' },
    ]);
    const service = new ConvertsService(db);

    await expect(service.promote(USER, 'c-1', {} as any)).rejects.toThrow(
      BadRequestException,
    );
  });

  it('promoting the same convert twice is refused, not duplicated', async () => {
    const db = dbFor((sql) => {
      if (/FROM converts WHERE id/.test(sql)) {
        return [{ id: 'c-1', stage: 'Planted in Parish', full_name: 'Grace' }];
      }
      if (/FROM members WHERE promoted_from_convert_id/.test(sql))
        return [{ id: 'm-1' }];
      if (/INSERT INTO members/.test(sql)) return [{ id: 'm-2' }];
      return [];
    });
    const service = new ConvertsService(db);

    await expect(service.promote(USER, 'c-1', {} as any)).rejects.toThrow(
      /already been promoted/,
    );
    expect(db.calls.some((c: any) => /INSERT INTO members/.test(c.sql))).toBe(
      false,
    );
  });
});

// ---------------------------------------------------------------- members

describe('MembersService', () => {
  it('registers a member and warns on a duplicate phone instead of blocking', async () => {
    const db = dbFor((sql) => {
      if (/SELECT id FROM members WHERE phone/.test(sql))
        return [{ id: 'existing' }];
      if (/INSERT INTO members/.test(sql))
        return [{ id: 'm-new', full_name: 'Grace' }];
      return [];
    });
    const service = new MembersService(db);

    const created: any = await service.create(USER, {
      fullName: 'Grace Adeyemi',
      phone: '+2348012345678',
      orgUnitId: USER.orgUnitId,
    } as any);

    // The warning travels with the created row as the id of the member who
    // already has that number: the clerk sees it, the write stands.
    expect(created.duplicate_phone_of).toBe('existing');
  });

  it('does not query for duplicates when no phone was given', async () => {
    const db = dbFor((sql) =>
      /INSERT INTO members/.test(sql) ? [{ id: 'm' }] : [],
    );
    const service = new MembersService(db);

    await service.create(USER, {
      fullName: 'No Phone',
      orgUnitId: USER.orgUnitId,
    } as any);

    expect(db.calls.some((c: any) => /WHERE phone/.test(c.sql))).toBe(false);
  });

  it('clamps page size and reports the filtered total', async () => {
    const db = dbFor((sql) =>
      /count\(\*\)/.test(sql) ? [{ count: '42' }] : [],
    );
    const service = new MembersService(db);

    const result: any = await service.list(USER, { pageSize: 9999 } as any);

    expect(result.pageSize).toBe(200);
    expect(result.total).toBe(42);
  });

  it('an invisible member is a 404', async () => {
    const service = new MembersService(dbFor(() => []));
    await expect(service.get(USER, 'm-1')).rejects.toThrow(NotFoundException);
  });
});

// ---------------------------------------------------------------- org units

describe('OrgUnitsService', () => {
  it('an out-of-scope unit is a 404 rather than a hint that it exists', async () => {
    const service = new OrgUnitsService(dbFor(() => []));
    await expect(service.get(USER, 'u-1')).rejects.toThrow(NotFoundException);
  });

  it('refuses every level that is not a real level', async () => {
    const service = new OrgUnitsService(dbFor(() => []));
    await expect(
      service.create(ADMIN, { level: 'diocese', name: 'Nope' } as any),
    ).rejects.toThrow(BadRequestException);
  });

  it('a country cannot be created under another country', async () => {
    // The level trigger would also refuse this; the API says so first, in words.
    const db = dbFor((sql) => {
      if (/SELECT level FROM org_units WHERE id = \$1/.test(sql)) {
        return [{ level: 'country', path: 'c1' }];
      }
      if (/INSERT INTO org_units/.test(sql)) return [{ id: 'x' }];
      return [];
    });
    const service = new OrgUnitsService(db);

    await expect(
      service.create(ADMIN, {
        level: 'country',
        name: 'Second root',
        parentId: 'p',
      } as any),
    ).rejects.toThrow(BadRequestException);
  });

  it('a parent must be exactly one level above its child', async () => {
    const db = dbFor((sql) => {
      if (/SELECT level FROM org_units WHERE id = \$1/.test(sql)) {
        return [{ level: 'region', path: 'c1.r1' }];
      }
      if (/INSERT INTO org_units/.test(sql)) return [{ id: 'x' }];
      return [];
    });
    const service = new OrgUnitsService(db);

    // parish under a region: two levels missing
    await expect(
      service.create(ADMIN, {
        level: 'parish',
        name: 'Too deep',
        parentId: 'p',
      } as any),
    ).rejects.toThrow(/one level/i);
  });

  it('a unit cannot be moved under itself or its own descendant', async () => {
    const paths: Record<string, { level: string; path: string }> = {
      a: { level: 'region', path: 'c1.r1' },
      b: { level: 'province', path: 'c1.r1.p1' },
    };
    const db = dbFor((sql, params) => {
      if (
        /SELECT level, path::text AS path FROM org_units WHERE id = \$1/.test(
          sql,
        )
      ) {
        const row = paths[params[0] as string];
        return row ? [row] : [];
      }
      if (/UPDATE org_units SET parent_id/.test(sql)) return [{ id: 'a' }];
      return [];
    });
    const service = new OrgUnitsService(db);

    await expect(service.move(ADMIN, 'a', 'a')).rejects.toThrow(
      /its own parent/i,
    );
    // b is inside a's subtree: re-parenting a under b would detach it
    await expect(service.move(ADMIN, 'a', 'b')).rejects.toThrow(
      BadRequestException,
    );
  });

  it('a parish cannot be moved under a zone (skipping the area level)', async () => {
    const rows: Record<string, { level: string; path: string }> = {
      p: { level: 'parish', path: 'c1.r1.pv1.z1.a1.p1' },
      z: { level: 'zone', path: 'c1.r1.pv1.z1' },
    };
    const db = dbFor((sql, params) => {
      if (
        /SELECT level, path::text AS path FROM org_units WHERE id = \$1/.test(
          sql,
        )
      ) {
        return [rows[params[0] as string]];
      }
      return [];
    });
    const service = new OrgUnitsService(db);

    await expect(service.move(ADMIN, 'p', 'z')).rejects.toThrow(
      /one level below/i,
    );
  });
});

// ---------------------------------------------------------------- users

describe('UsersService', () => {
  it('never selects the password hash', async () => {
    const db = dbFor(() => []);
    const service = new UsersService(db);

    await service.list(ADMIN, {} as any);

    const select = db.calls[0];
    expect(select.sql).not.toMatch(/password_hash/);
  });

  it('an invisible user is a 404', async () => {
    const service = new UsersService(dbFor(() => []));
    await expect(service.get(USER, 'u-1')).rejects.toThrow(NotFoundException);
  });
});
