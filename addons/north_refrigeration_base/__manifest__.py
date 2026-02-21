# -*- coding: utf-8 -*-
{
    'name': 'North Refrigeration Base',
    'version': '1.0.0',
    'category': 'Custom',
    'summary': 'Base module for North Refrigeration customizations',
    'description': """
        North Refrigeration ERP Base Module
        ====================================

        This is the foundation module for North Refrigeration business logic.

        Features:
        ---------
        * Custom fields and models
        * Business-specific workflows
        * Integration configurations

        Author: North Refrigeration Team
    """,
    'author': 'North Refrigeration',
    'website': 'https://erp-northrefrigeration.com',
    'license': 'LGPL-3',
    'depends': [
        'base',
        'sale',
        'stock',
    ],
    'data': [
        'security/ir.model.access.csv',
        # 'views/custom_views.xml',
        # 'data/default_data.xml',
    ],
    'demo': [],
    'installable': True,
    'application': False,
    'auto_install': False,
}
