# Odoo Custom Module Development Guide

This guide covers how to develop custom Odoo modules for North Refrigeration ERP.

## Table of Contents
1. [Module Structure](#module-structure)
2. [Creating a New Module](#creating-a-new-module)
3. [Module Components](#module-components)
4. [Development Workflow](#development-workflow)
5. [Testing](#testing)
6. [Best Practices](#best-practices)
7. [Common Patterns](#common-patterns)

---

## Module Structure

A typical Odoo module has the following structure:

```
module_name/
├── __init__.py                 # Python package initializer
├── __manifest__.py             # Module metadata and dependencies
├── models/                     # Business logic (Python models)
│   ├── __init__.py
│   ├── model_name.py
│   └── another_model.py
├── views/                      # UI definitions (XML)
│   ├── menu_views.xml
│   ├── model_views.xml
│   └── templates.xml
├── security/                   # Access rights and rules
│   ├── ir.model.access.csv
│   └── security_rules.xml
├── data/                       # Default data
│   └── default_data.xml
├── static/                     # Static assets
│   ├── description/
│   │   ├── icon.png
│   │   └── index.html
│   └── src/
│       ├── js/
│       ├── css/
│       └── img/
├── wizards/                    # Transient models (wizards)
│   ├── __init__.py
│   └── wizard_name.py
├── reports/                    # Report definitions
│   ├── report_templates.xml
│   └── report_actions.xml
└── tests/                      # Unit tests
    ├── __init__.py
    └── test_module.py
```

---

## Creating a New Module

### Method 1: Using Odoo Scaffold (Recommended)

```bash
cd /path/to/custom-addons
odoo scaffold module_name
```

This creates a basic module structure.

### Method 2: Manual Creation

```bash
cd north-refrigeration-odoo-custom/addons
mkdir my_custom_module
cd my_custom_module
```

Create the essential files:

**1. `__init__.py`:**
```python
# -*- coding: utf-8 -*-
from . import models
from . import wizards  # If you have wizards
```

**2. `__manifest__.py`:**
```python
# -*- coding: utf-8 -*-
{
    'name': 'My Custom Module',
    'version': '1.0.0',
    'category': 'Custom',
    'summary': 'Short description of the module',
    'description': """
        Long description of the module.
        What it does, why it exists, etc.
    """,
    'author': 'North Refrigeration',
    'website': 'https://erp-northrefrigeration.com',
    'license': 'LGPL-3',
    'depends': [
        'base',
        'sale',        # Add modules your module depends on
        'stock',
    ],
    'data': [
        'security/ir.model.access.csv',
        'views/menu_views.xml',
        'views/model_views.xml',
        'data/default_data.xml',
    ],
    'demo': [],
    'installable': True,
    'application': False,
    'auto_install': False,
}
```

**Key Manifest Fields:**
- `name`: Display name of the module
- `version`: Module version (semantic versioning recommended)
- `depends`: List of required modules
- `data`: XML/CSV files to load (order matters!)
- `installable`: Set to True for production modules
- `application`: True if it's a standalone app, False for extensions
- `auto_install`: True to auto-install when dependencies are met

---

## Module Components

### 1. Models (Python Classes)

Create `models/__init__.py`:
```python
# -*- coding: utf-8 -*-
from . import product_extension
```

Create `models/product_extension.py`:
```python
# -*- coding: utf-8 -*-
from odoo import models, fields, api
from odoo.exceptions import UserError, ValidationError


class ProductTemplate(models.Model):
    _inherit = 'product.template'  # Extend existing model

    # Add custom fields
    refrigeration_type = fields.Selection([
        ('commercial', 'Commercial'),
        ('industrial', 'Industrial'),
        ('residential', 'Residential'),
    ], string='Refrigeration Type')

    min_temperature = fields.Float(string='Min Temperature (°F)')
    max_temperature = fields.Float(string='Max Temperature (°F)')

    # Computed field
    temperature_range = fields.Char(
        string='Temperature Range',
        compute='_compute_temperature_range',
        store=True
    )

    # Compute method
    @api.depends('min_temperature', 'max_temperature')
    def _compute_temperature_range(self):
        for record in self:
            if record.min_temperature and record.max_temperature:
                record.temperature_range = f"{record.min_temperature}°F to {record.max_temperature}°F"
            else:
                record.temperature_range = ''

    # Constraint
    @api.constrains('min_temperature', 'max_temperature')
    def _check_temperature_range(self):
        for record in self:
            if record.min_temperature and record.max_temperature:
                if record.min_temperature >= record.max_temperature:
                    raise ValidationError("Minimum temperature must be less than maximum temperature")

    # Override method
    def write(self, vals):
        # Custom logic before write
        res = super(ProductTemplate, self).write(vals)
        # Custom logic after write
        return res
```

### 2. Views (XML)

Create `views/product_views.xml`:
```xml
<?xml version="1.0" encoding="utf-8"?>
<odoo>
    <!-- Form View Extension -->
    <record id="view_product_template_form_inherit" model="ir.ui.view">
        <field name="name">product.template.form.inherit</field>
        <field name="model">product.template</field>
        <field name="inherit_id" ref="product.product_template_form_view"/>
        <field name="arch" type="xml">
            <xpath expr="//field[@name='type']" position="after">
                <field name="refrigeration_type"/>
                <field name="min_temperature"/>
                <field name="max_temperature"/>
                <field name="temperature_range"/>
            </xpath>
        </field>
    </record>

    <!-- Tree View Extension -->
    <record id="view_product_template_tree_inherit" model="ir.ui.view">
        <field name="name">product.template.tree.inherit</field>
        <field name="model">product.template</field>
        <field name="inherit_id" ref="product.product_template_tree_view"/>
        <field name="arch" type="xml">
            <xpath expr="//field[@name='name']" position="after">
                <field name="refrigeration_type"/>
            </xpath>
        </field>
    </record>
</odoo>
```

### 3. Security

Create `security/ir.model.access.csv`:
```csv
id,name,model_id:id,group_id:id,perm_read,perm_write,perm_create,perm_unlink
access_custom_model_user,custom.model.user,model_custom_model,base.group_user,1,0,0,0
access_custom_model_manager,custom.model.manager,model_custom_model,base.group_system,1,1,1,1
```

Format: `id,name,model_id:id,group_id:id,read,write,create,delete`

### 4. Menu Items

Create `views/menu_views.xml`:
```xml
<?xml version="1.0" encoding="utf-8"?>
<odoo>
    <!-- Root Menu -->
    <menuitem id="menu_refrigeration_root"
              name="Refrigeration"
              sequence="10"/>

    <!-- Sub Menu -->
    <menuitem id="menu_refrigeration_config"
              name="Configuration"
              parent="menu_refrigeration_root"
              sequence="100"/>

    <!-- Action -->
    <record id="action_refrigeration_equipment" model="ir.actions.act_window">
        <field name="name">Equipment</field>
        <field name="res_model">refrigeration.equipment</field>
        <field name="view_mode">tree,form</field>
    </record>

    <!-- Menu Item with Action -->
    <menuitem id="menu_refrigeration_equipment"
              name="Equipment"
              parent="menu_refrigeration_root"
              action="action_refrigeration_equipment"
              sequence="10"/>
</odoo>
```

---

## Development Workflow

### 1. Local Development Setup

Clone the repository:
```bash
git clone https://github.com/forgecloudify/north-refrigeration-odoo-custom.git
cd north-refrigeration-odoo-custom
```

Create a development branch:
```bash
git checkout -b feature/my-new-feature
```

### 2. Install Module Locally

Option A: Using Odoo CLI:
```bash
odoo -d my_dev_db -i my_custom_module --addons-path=/path/to/custom-addons
```

Option B: Through Web Interface:
1. Start Odoo in development mode
2. Apps → Update Apps List
3. Search for your module
4. Click Install

### 3. Development Mode

Enable developer mode in Odoo:
- Settings → Activate Developer Mode

Benefits:
- View technical names
- Edit views directly
- Debug mode
- Performance metrics

### 4. Update Module After Changes

```bash
# Option 1: CLI
odoo -d my_dev_db -u my_custom_module --stop-after-init

# Option 2: Web Interface
Apps → My Custom Module → Upgrade
```

### 5. Testing Changes

```bash
# Run module tests
odoo -d test_db -i my_custom_module --test-enable --stop-after-init --log-level=test
```

### 6. Commit and Push

```bash
git add .
git commit -m "Add: Custom refrigeration fields to products"
git push origin feature/my-new-feature
```

### 7. Create Pull Request

1. Go to GitHub repository
2. Create Pull Request from your branch to `main`
3. Wait for CI tests to pass
4. Request code review
5. Merge after approval

---

## Testing

### Unit Tests

Create `tests/test_product.py`:
```python
# -*- coding: utf-8 -*-
from odoo.tests import TransactionCase
from odoo.exceptions import ValidationError


class TestProductExtension(TransactionCase):

    def setUp(self):
        super(TestProductExtension, self).setUp()
        self.Product = self.env['product.template']

    def test_temperature_range_computation(self):
        """Test that temperature range is computed correctly"""
        product = self.Product.create({
            'name': 'Test Freezer',
            'min_temperature': -10.0,
            'max_temperature': 40.0,
        })
        self.assertEqual(product.temperature_range, '-10.0°F to 40.0°F')

    def test_temperature_constraint(self):
        """Test that min cannot exceed max temperature"""
        with self.assertRaises(ValidationError):
            self.Product.create({
                'name': 'Invalid Product',
                'min_temperature': 50.0,
                'max_temperature': 10.0,
            })
```

### Running Tests

```bash
# Run all tests for a module
odoo -d test_db -i my_module --test-enable --stop-after-init

# Run specific test
odoo -d test_db --test-tags /my_module
```

---

## Best Practices

### Code Style

Follow Odoo's coding guidelines:
```python
# Use proper imports
from odoo import models, fields, api, _
from odoo.exceptions import UserError, ValidationError

# Use proper indentation (4 spaces)
# Use meaningful variable names
# Add docstrings to functions

class MyModel(models.Model):
    """Description of the model"""
    _name = 'my.model'
    _description = 'My Model Description'

    def my_method(self):
        """Method description"""
        pass
```

### Security

1. **Always define access rights** in `ir.model.access.csv`
2. **Use groups** for permission control
3. **Never expose sensitive data** in computed fields without proper access control
4. **Validate user input** using constraints

### Performance

1. **Use `@api.depends` correctly** for computed fields
2. **Store computed fields** when appropriate: `store=True`
3. **Use database indexes** for frequently searched fields: `index=True`
4. **Avoid loops** when possible, use recordsets
5. **Use `@api.model`** for methods that don't need record context

### XML Views

1. **Use proper XPath** for view inheritance
2. **Keep views simple** and readable
3. **Group related fields** together
4. **Use notebooks** for organizing many fields

### Data Files

1. **Use external IDs** consistently: `module_name.record_id`
2. **Order matters** in manifest `data` list
3. **Use noupdate** for data that shouldn't be overwritten:
   ```xml
   <data noupdate="1">
       <!-- Data here -->
   </data>
   ```

---

## Common Patterns

### 1. Extending Existing Models

```python
class SaleOrder(models.Model):
    _inherit = 'sale.order'

    custom_field = fields.Char('Custom Field')
```

### 2. Creating New Models

```python
class RefrigerationEquipment(models.Model):
    _name = 'refrigeration.equipment'
    _description = 'Refrigeration Equipment'

    name = fields.Char('Name', required=True)
    partner_id = fields.Many2one('res.partner', string='Customer')
```

### 3. Many2one Relationships

```python
customer_id = fields.Many2one('res.partner', string='Customer', required=True)
```

### 4. One2many Relationships

```python
# In parent model
line_ids = fields.One2many('sale.order.line', 'order_id', string='Lines')

# In child model
order_id = fields.Many2one('sale.order', string='Order')
```

### 5. Many2many Relationships

```python
tag_ids = fields.Many2many('product.tag', string='Tags')
```

### 6. Computed Fields

```python
total = fields.Float('Total', compute='_compute_total', store=True)

@api.depends('line_ids.subtotal')
def _compute_total(self):
    for record in self:
        record.total = sum(record.line_ids.mapped('subtotal'))
```

### 7. Onchange Methods

```python
@api.onchange('product_id')
def _onchange_product_id(self):
    if self.product_id:
        self.price_unit = self.product_id.list_price
```

### 8. CRUD Operations

```python
# Create
record = self.env['model.name'].create({'field': 'value'})

# Read
records = self.env['model.name'].search([('field', '=', 'value')])
record = self.env['model.name'].browse(record_id)

# Update
record.write({'field': 'new_value'})

# Delete
record.unlink()
```

---

## Debugging

### Enable Debug Mode

```bash
# Start Odoo with debug logging
odoo --dev=all --log-level=debug
```

### Using Python Debugger

```python
import pdb; pdb.set_trace()  # Add breakpoint
```

### Log Messages

```python
import logging
_logger = logging.getLogger(__name__)

_logger.info('Information message')
_logger.warning('Warning message')
_logger.error('Error message')
```

---

## Resources

- [Official Odoo Documentation](https://www.odoo.com/documentation/19.0/)
- [Odoo Developer Tutorials](https://www.odoo.com/documentation/19.0/developer/tutorials.html)
- [Odoo ORM API](https://www.odoo.com/documentation/19.0/developer/reference/backend/orm.html)
- [Odoo View Architecture](https://www.odoo.com/documentation/19.0/developer/reference/backend/views.html)

---

## Getting Help

1. Check [Official Documentation](https://www.odoo.com/documentation/19.0/)
2. Search [Odoo Forum](https://www.odoo.com/forum)
3. Ask your team members
4. Open an issue in the repository

Happy developing! 🚀
