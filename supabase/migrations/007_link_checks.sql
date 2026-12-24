-- MockPacker link checks · run after 006.
--
-- Product links and tracking links must be web addresses (http or https). The
-- app checks this too, but rows can also be written straight through the API,
-- so the database enforces it for every client.
--
-- Deploy the matching web app version FIRST, then run this. That version turns
-- "nordstrom.com/dresses" into a full link before saving; older versions would
-- show a database error instead.
--
-- Existing rows: a bare domain gets https:// in front, and any other value that
-- isn't a web link is cleared (the app already hides those). Safe to re-run.

update packing_items set product_url = btrim(product_url)
where product_url <> btrim(product_url);
update packing_items set product_url = 'https://' || product_url
where product_url ~* '^[a-z0-9-]+(\.[a-z0-9-]+)+([/?#]|$)';
update packing_items set product_url = null
where product_url !~* '^https?://[^[:space:]/]';

update shipments set tracking_url = btrim(tracking_url)
where tracking_url <> btrim(tracking_url);
update shipments set tracking_url = 'https://' || tracking_url
where tracking_url ~* '^[a-z0-9-]+(\.[a-z0-9-]+)+([/?#]|$)';
update shipments set tracking_url = null
where tracking_url !~* '^https?://[^[:space:]/]';

alter table packing_items drop constraint if exists packing_items_product_url_web;
alter table packing_items add constraint packing_items_product_url_web
  check (product_url ~* '^https?://[^[:space:]/]');

alter table shipments drop constraint if exists shipments_tracking_url_web;
alter table shipments add constraint shipments_tracking_url_web
  check (tracking_url ~* '^https?://[^[:space:]/]');
